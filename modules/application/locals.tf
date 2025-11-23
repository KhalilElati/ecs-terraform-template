locals {
  services = {
    proxy = {
      task_name = "proxy"
      task_cpu = 256
      task_memory = 512
      port_mappings = [
        {
          containerPort = 80,
          hostPort = 80
        },
        {
          containerPort = 443,
          hostPort = 443
        }
      ]
      load_balancer = [
        {
          port = 80
          target_group_arn = aws_lb_target_group.http_target_group.arn
        },
        {
          port = 443
          target_group_arn = aws_lb_target_group.https_target_group.arn
        }
      ]
    },
    admin = {
      task_name = "admin"
      task_cpu = 256
      task_memory = 512
      port_mappings = [
        {
          containerPort = 8081,
          hostPort = 8081
        }
      ]
      load_balancer = []
    },
    api = {
      task_name = "api"
      task_cpu = 256
      task_memory = 512
      port_mappings = [
        {
          containerPort = 3000,
          hostPort = 3000
        }
      ]
      load_balancer = []
    },
    front = {
      task_name = "front"
      task_cpu = 256
      task_memory = 512
      port_mappings = [
        {
          containerPort = 8080,
          hostPort = 8080
        }
      ]
      load_balancer = []
    },
    images = {
      task_name = "images"
      task_cpu = 256
      task_memory = 512
      port_mappings = [
        {
          containerPort = 8082,
          hostPort = 8082
        }
      ]
      load_balancer = []
    }
  }
}
