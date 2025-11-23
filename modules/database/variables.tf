variable "name" {
    type = string
    description = "The name of this deployment"
}

variable "vpc_cidr_prefix" {
    type = string
    description = "The cidr prefix of the VPC that will be created by this module"
}

variable "peer_vpc_id" {
    type = string
    description = "The Id of the VPC to peer with the vpc created by this module"
}

variable "peer_route_table_ids" {
  description = "The route table ids in which to add a peering connection route to"
  type = list(string)
}

variable "stage" {
    type = string
    description = "The development stage this deployment will belong to"
}

variable "ssh_key" {
    type = string
    description = "The ssh key to attach to the ec2 instance for ssh access"
}

variable "user_data_path" {
    type = string
    description = "Path to the file that contains the user data script for this instance"
}

variable "data_volume_id" {
  description = "The ID of the EBS volume that stores the database data for this instance"
  type = string
}

variable "domain_name" {
  description = "The 2nd level domain name in which to create the record pointing to this instance"
  type = string
}