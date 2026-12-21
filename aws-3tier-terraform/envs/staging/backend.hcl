# terraform init -backend-config=backend.hcl
bucket         = "CHANGE-ME-tf-state"     # output "bucket" of ../../state-backend
key            = "3tier/staging/terraform.tfstate"
region         = "ap-south-1"
dynamodb_table = "terraform-locks"
encrypt        = true
