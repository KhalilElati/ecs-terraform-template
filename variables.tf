variable "aws_profile" {
  description = "Local aws profile to use"
  default = "example"
  type = string
}

variable "name" {
  description = "The name of this deployment"
  default = "example"
  type = string
}

variable "vpc_cidr_prefix" {
  default = {
    development = "10.10"
    production  = "10.0"
  }
}

variable "database_vpc_cidr_prefix" {
  default = {
    development = "10.20"
    production  = "10.30"
  }
}

variable "domain_name" {
  description = "The domain name the application will be reachable at."
  default = {
    development = "dev.example.com"
    production  = "example.com"
  }
}

variable "stages" {
  description = "Application stages of this project"
  type = list(string)
  default = [ "production", "development" ]
}

variable "database_public_key" {
  description = "Public key to attach to the database instances for ssh access"
  type = string
  default = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQC5lgDMrActgqMDLpkzl87RiCQXIxf2qUfSx32G7OYQUkFOgrGT1WxjnLX6KbHxAfWXHFMhDa8rk4ZYfctKrQqshEdDHw/6y36BrCLGF/Tlw7VA1lxdTkO64fw3w3k4l7crTIvrQO//jLv6flB6iXEM0NiBQEjypkGyrEj7UDtQYrj4AipBJoejtAV7JqUVb2CQ8FIvjsBHmSsw5jeIMLbNmKy86NKxddzNA+h0N5gurtQSNtfCfRqGZo6a1t4hNpT/6n0zY4lxu43Sl/+F8+pocNCo07rEmF6F9cJpnG67i6KEw46ybLWD9xyifQp7L0py8o1soSAXk2sUjxq3LOzf example-database"
}