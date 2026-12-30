# Azure setup

Terraform describes the hosting: a resource group, a Static Web App on the Free plan, and the domain. You run it from your PC, in PowerShell. GitHub Actions only uploads the finished site.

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

In **Git Bash**, from the root of this repo. The token goes straight to GitHub without being shown. Don't use PowerShell for this: it can add hidden characters, and Azure then answers `deployment_token provided was invalid`.

```bash
terraform -chdir=infra output -raw deployment_token | gh secret set AZURE_STATIC_WEB_APPS_API_TOKEN -R Cloufish/blog
```

## 5. Connect the domain

Azure checks the DNS record while Terraform runs, so the record has to exist first.

1. In Cloudflare, add a record. Leave all the others alone.

   | Field | Value |
   |---|---|
   | Type | `CNAME` |
   | Name | `blog` |
   | Target | the value of `terraform output -raw default_host_name` |
   | Proxy status | **DNS only** |

2. Run `terraform plan` (`1 to add`), then `terraform apply`. It waits until Azure has checked the record.
3. Open <https://blog.cloufish.xyz>. The certificate can take a few minutes.

Keep the record on **DNS only**. Azure renews the certificate by itself, and needs to see that the domain points to it.

The Free plan allows two custom domains. To change the address, detach the old one first (`custom_domain_enabled` set to `false`, then `apply`), and only then attach the new one. Don't detach a domain that is still `Validating`: Azure can take very long to remove it.

`cloufish.xyz` and `www` are not attached to Azure. A Cloudflare redirect rule, set by hand, sends both to the blog. It must name those two hosts exactly. A wildcard would also catch every other service on the domain.

When building from scratch, run step 3 with `terraform apply "-var=custom_domain_enabled=false"`, because the record cannot exist before the site does.

## Remove everything

`terraform destroy` removes the site. `az group delete -n rg-tfstate` removes the state storage. Remove the `blog` DNS record first, so the domain does not point to an address someone else could claim.
