data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  task_template = templatefile(
    "./templates/task-definition.tpl",
    {
      "name" = "${var.project_name}"
      "image" = "${var.task_name}"
      "log_group" = "/ecs/${var.project_name}-${var.stage}-cluster"
      "region" = data.aws_region.current.name
      "registry" = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${data.aws_region.current.name}.amazonaws.com"
      "environment" = "${var.environment}"
      "port_mappings" = "${var.port_mappings}"
      "env_files" = "${var.env_files}"
      "tag" = "${var.image_tag}"
    }
  )
}

resource "aws_ecs_task_definition" "task_definition" {
  family = "${var.project_name}-${var.task_name}-${var.stage}-task-definition"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.task_cpu
  memory                   = var.task_memory
  execution_role_arn = var.task_execution_role_arn
  task_role_arn = var.task_role_arn
  container_definitions = local.task_template
}

resource "aws_service_discovery_service" "service_discovery" {
  name = "${var.project_name}-${var.task_name}"

  dns_config {
    namespace_id = var.service_discovery_namespace_id

    dns_records {
      ttl  = 10
      type = "A"
    }

    routing_policy = "MULTIVALUE"
  }

  health_check_custom_config {
    failure_threshold = 1
  }
}

resource "aws_ecs_service" "service" {
  name            = "${var.project_name}-${var.task_name}-${var.stage}"
  cluster         = var.cluster_id
  task_definition = aws_ecs_task_definition.task_definition.arn
  enable_execute_command = true
  launch_type = "FARGATE"
  scheduling_strategy = "REPLICA"
  desired_count   = 1
  
  dynamic "load_balancer" {
    for_each = var.load_balancer

    content {
        target_group_arn = load_balancer.value.target_group_arn
        container_name = "${var.project_name}-proxy"
        container_port = load_balancer.value.port
    }
  }
  
  service_registries {
    registry_arn = aws_service_discovery_service.service_discovery.arn
  }

  network_configuration {
    subnets = var.subnets
    security_groups = var.security_groups
    assign_public_ip = true
  }
}
