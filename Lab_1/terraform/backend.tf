# Copy to Lab_1/terraform/backend.tf. Requires Terraform >= 1.10.
# Bucket, key and region are supplied by terraform init -backend-config.
terraform {
  backend "s3" {
    bucket       = "nt548-bucket-lab"
    key          = "share/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
