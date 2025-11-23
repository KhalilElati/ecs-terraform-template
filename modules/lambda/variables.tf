variable "aws_profile" {
  description = "Local aws profile to use"
  default = "example"
 type = string
}

variable "name" {
  description = "The name of the project this API belongs to"
  default = "example"
  type = string
  }

variable "stage" {
  description = "The stage working on"
  default = "development"
  type = string 
}