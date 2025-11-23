terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 4.9.0"
    }

    validation = {
      source = "articulate/validation"
    }

  }
}

provider "aws" {
  region = "eu-west-1"
  profile = var.aws_profile
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

data "validation" "workspace_validation" {
    condition = contains(["development", "production"], local.stage)
    error_message = "The workspace should be either 'development' or 'production'"
}


module "application" {
  source = "./modules/application"

  name = var.name
  stage = local.stage
  domain_name = local.domain_name
  vpc_cidr_prefix = local.cidr_prefix
}

resource "aws_ebs_volume" "database_data" {
  availability_zone = local.az
  size = 30
}

module "database" {
  source = "./modules/database"

  name = "${var.name}-database"
  stage = local.stage
  data_volume_id = aws_ebs_volume.database_data.id
  ssh_key = var.database_public_key
  user_data_path = "./resources/database/userdata"
  vpc_cidr_prefix = local.database_cidr_prefix
  peer_vpc_id = module.application.vpc_id
  peer_route_table_ids = module.application.public_route_table_ids
  domain_name = local.domain_name
}

module "lambda" {
  source = "./modules/lambda"
  
  name = var.name
  stage = local.stage
  aws_profile = var.aws_profile
}