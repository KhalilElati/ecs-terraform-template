variable "name" {
  description = "The name of this deployment"
  default = "example"
  type = string

}

variable "stage" {
  description = "The development stage this application is being deployed in"
  type = string
}

variable "vpc_cidr_prefix" {
  description = "The cidr prefix of the VPC of this application in the chosen stage"
  type = string
}

variable "domain_name" {
  description = "The domain name the application will be reachable at."
  type = string
}
