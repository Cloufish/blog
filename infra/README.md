# Azure setup

Terraform describes the hosting: a resource group, a Static Web App on the Free plan, and the two domains. You run it from your PC, in PowerShell. GitHub Actions only uploads the finished site.

Never commit `backend.hcl` or anything from Terraform's state. This repo is public.

## 1. Sign in

```powershell
az login
az account show --query "{name:name, id:id}"
```

The first command opens a browser. The second shows which subscription everything below will use.

## 2. Create a home for Terraform's state (once)

Terraform remembers what it created in a state file. That file contains the deployment token, so it goes into private storage in Azure.

Run these one at a time in the same PowerShell window, because `$sa` and `$scope` are reused. If one shows an error, stop there: the ones after it depend on it.

```powershell
# Let this subscription use storage accounts
az provider register --namespace Microsoft.Storage --wait

# A separate group, so deleting the blog never deletes its state
az group create -n rg-tfstate -l polandcentral

# Storage names are unique across all of Azure, hence the random number.
# No public access, and no shared keys: only your own sign-in works.
$sa = "stblogtf" + (Get-Random -Minimum 100000 -Maximum 999999)
az storage account create -n $sa -g rg-tfstate -l polandcentral --sku Standard_LRS --kind StorageV2 --min-tls-version TLS1_2 --allow-blob-public-access false --allow-shared-key-access false

# Keep old versions of the state, in case one gets damaged
az storage account blob-service-properties update --account-name $sa -g rg-tfstate --enable-versioning true

# Owning a subscription does not include reading the data in it, so grant that
$scope = az storage account show -n $sa -g rg-tfstate --query id -o tsv
$me = az ad signed-in-user show --query id -o tsv
az role assignment create --assignee-object-id $me --assignee-principal-type User --role "Storage Blob Data Contributor" --scope $scope

# The folder for the state file
az storage container create -n tfstate --account-name $sa --auth-mode login
```

The role can take a few minutes to start working. If the last command is refused, wait and run it again.

Then write the settings file, from the root of this repo:

```powershell
(Get-Content infra\backend.hcl.example) -replace 'storage_account_name = ""', "storage_account_name = `"$sa`"" | Set-Content -Encoding ascii infra\backend.hcl
```

If Azure says a region is `not accepting new customers`, use another one, such as `swedencentral` or `northeurope`.

## 3. Create the site

```powershell
cd infra
terraform init "-backend-config=backend.hcl"
terraform plan
terraform apply
```

`plan` only shows what would change. The first time it should say `2 to add, 0 to change, 0 to destroy`. `apply` shows the same list and waits for you to type `yes`.

## 4. Give GitHub the deployment token

In Git Bash, from the root of this repo. The token goes straight to GitHub without being shown.

```bash
terraform -chdir=infra output -raw deployment_token | gh secret set AZURE_STATIC_WEB_APPS_API_TOKEN -R Cloufish/blog
```

## 5. Connect the domain

The order matters. Azure checks the `www` record while Terraform runs, so that record has to exist first.

1. In Cloudflare, export the DNS records and keep the file outside this repo.
2. Point `www` to Azure: a CNAME with the value of `terraform output -raw default_host_name`, set to **DNS only**.
3. Set the default of `custom_domains_enabled` to `true` in `variables.tf`, then run `terraform plan` (`2 to add`) and `terraform apply`.
4. Add a TXT record for `@` with the value of `terraform output -raw apex_validation_token`. Terraform does not wait for this check. Repeat this until both names are `Ready`:

   ```powershell
   az staticwebapp hostname list -n swa-blog -g rg-blog -o table
   ```

5. Point `@` to Azure: a CNAME with the same value as `www`, also **DNS only**.
6. In the Azure Portal, open the app's custom domains and set `cloufish.xyz` as the default, so that `www` redirects to it.
7. Run `terraform apply` once more. Azure clears the validation token after use, and this records that. After it, `terraform plan` should say `No changes`.

Keep both records on **DNS only**. Azure renews the certificate by itself, and needs to see that the domain points to it.

## Remove everything

`terraform destroy` removes the site. `az group delete -n rg-tfstate` removes the state storage. Remove the DNS records first, so the domain does not point to an address someone else could claim.
