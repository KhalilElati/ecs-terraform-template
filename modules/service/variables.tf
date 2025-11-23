variable "stage" {
  type = string
  description = "The development stage of this task"
}

variable "project_name" {
    type = string
    description = "The name of the project to which this service belongs"
}

variable "task_name" {
    type = string
    description = "The name of the task which will be deployed in the created service"
}

variable "task_role_arn" {
    type = string
    description = "Task role"
}

variable "task_execution_role_arn" {
    type = string
    description = "Task execution role"
}

variable "cluster_id" {
    type = string
    description = "The id of the cluster in which to deploy the service"
}

variable "task_cpu" {
    type = number
    description = "The cpu units to allocate to the task. Warning: refer to https://docs.aws.amazon.com/AmazonECS/latest/developerguide/AWS_Fargate.html"
}

variable "task_memory" {
    type = number
    description = "The ram ammount in MB to allocate to the task. Warning: refer to https://docs.aws.amazon.com/AmazonECS/latest/developerguide/AWS_Fargate.html"
}

variable "service_discovery_namespace_id" {
    type = string
    description = "The id of the service discovery namespace"
}

variable "load_balancer" {
    type = list(object({
        port = number
        target_group_arn = string
    }))

    nullable = false
    default = []
    description = "List of target groups to attach to task if any"
}

variable "environment" {
    type = list(object({
        name: string
        value: any
    }))
    
    default = []
}

variable "env_files" {
    description = "The s3 URI of the env files"
    type = list(object({
        value: string
        type: string
    }))
    default = []
}

variable "port_mappings" {
    type = list(object({
        containerPort: number
        hostPort: number
    }))
    
    default = []
}

variable "image_tag" {
    type = string
    description = "Tag of the image to deploy"
    default = "latest"
}

variable "subnets" {
    type = list(string)
    description = "Subnets in which task will be deployed"
}

variable "security_groups" {
    type = list(string)
    description = "Security groups to attach to task"
}