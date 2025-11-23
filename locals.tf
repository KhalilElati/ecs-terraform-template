locals {
  stage = terraform.workspace
  cidr_prefix = var.vpc_cidr_prefix[local.stage]
  database_cidr_prefix = var.database_vpc_cidr_prefix[local.stage]
  domain_name = var.domain_name[local.stage]
  az = "${data.aws_region.current.name}a"
}
