module "vpc" {
  source = "terraform-aws-modules/vpc/aws"

  name = "${var.name}-${var.stage}-vpc"
  cidr = "${var.vpc_cidr_prefix}.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  enable_dhcp_options = true
  dhcp_options_domain_name = "${var.name}.service.local"

  azs             = ["eu-west-1a", "eu-west-1b", "eu-west-1c"]
  private_subnets = ["${var.vpc_cidr_prefix}.1.0/24", "${var.vpc_cidr_prefix}.2.0/24", "${var.vpc_cidr_prefix}.3.0/24"]
  public_subnets  = ["${var.vpc_cidr_prefix}.11.0/24", "${var.vpc_cidr_prefix}.12.0/24", "${var.vpc_cidr_prefix}.13.0/24"]

}

resource "aws_ecs_cluster" "cluster" {
    name = "${var.name}-${var.stage}-cluster"
}

resource "aws_lb_target_group" "http_target_group" {
  name     = "${var.name}-${var.stage}-http"
  port     = 80
  protocol = "TCP"
  target_type = "ip"
  vpc_id   = module.vpc.vpc_id
}

resource "aws_lb_target_group" "https_target_group" {
  name     = "${var.name}-${var.stage}-https"
  port     = 443
  protocol = "TLS"
  target_type = "ip"
  vpc_id   = module.vpc.vpc_id
}

resource "aws_acm_certificate" "ssl_certificate" {
  domain_name       = var.domain_name
  validation_method = "DNS"
  
  subject_alternative_names = [
    "*.${var.domain_name}"
  ]

  tags = {
    Environment = "${var.stage}"
  }

  lifecycle {
    create_before_destroy = true
  }
}

data "aws_route53_zone" "route53_zone" {
  name         = "${var.domain_name}."
  private_zone = false
}

resource "aws_route53_record" "domain_validation_records" {
  for_each = {
    for dvo in aws_acm_certificate.ssl_certificate.domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
  }

  allow_overwrite = true
  name            = each.value.name
  records         = [each.value.record]
  ttl             = 60
  type            = each.value.type
  zone_id         = data.aws_route53_zone.route53_zone.zone_id
}

resource "aws_lb" "load_balancer" {
  name               = "${var.name}-${var.stage}-lb"
  internal           = false
  load_balancer_type = "network"
  subnets            = module.vpc.public_subnets
}

resource "aws_route53_record" "lb_domain_record" {
  zone_id = data.aws_route53_zone.route53_zone.zone_id
  name    = "${var.domain_name}"
  type    = "A"

  alias {
    name                   = aws_lb.load_balancer.dns_name
    zone_id                = aws_lb.load_balancer.zone_id
    evaluate_target_health = true
  }

}


resource "aws_lb_listener" "lb_http_listener" {
    default_action {
      target_group_arn = aws_lb_target_group.http_target_group.arn
      type = "forward"
    }

    load_balancer_arn = aws_lb.load_balancer.arn
    protocol = "TCP"
    port = 80
}

resource "aws_lb_listener" "lb_https_listener" {
    default_action {
      target_group_arn = aws_lb_target_group.https_target_group.arn
      type = "forward"
    }

    load_balancer_arn = aws_lb.load_balancer.arn
    protocol = "TLS"
    port = 443
    ssl_policy = "ELBSecurityPolicy-2016-08"
    certificate_arn = aws_acm_certificate.ssl_certificate.arn
    alpn_policy = "HTTP2Preferred"
}

data "aws_iam_policy_document" "task_execution_role_policy_document" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "ecs_task_execution_s3_role_policy" {
  statement {
    actions = [ "s3:GetBucketLocation" ]
    resources = [ "arn:aws:s3:::example-configuration" ]
  }

  statement {
    actions = [ "s3:GetObject" ]
    resources = [ "arn:aws:s3:::example-configuration/*" ]
  }
}

resource "aws_iam_role" "ecs_task_execution_role" {
  name               = "${var.name}-${var.stage}-fargate-execution-role"
  assume_role_policy = data.aws_iam_policy_document.task_execution_role_policy_document.json
  inline_policy {
    name = "s3_env_access"
    policy = data.aws_iam_policy_document.ecs_task_execution_s3_role_policy.json
  }
}

data "aws_iam_policy" "ecs_task_execution_role_policy" {
  arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy_attachment" "ecs_task_execution_role" {
  role       = aws_iam_role.ecs_task_execution_role.name
  policy_arn = data.aws_iam_policy.ecs_task_execution_role_policy.arn
}

resource "aws_iam_policy" "container_exec_policy" {
  name        = "ContainerExecPolicy-${var.stage}"
  path        = "/"
  description = "Policy that allows ECS tasks to use ssmmessages in order to be exec'd into"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "ssmmessages:CreateControlChannel",
          "ssmmessages:CreateDataChannel",
          "ssmmessages:OpenControlChannel",
          "ssmmessages:OpenDataChannel"
        ]
        Effect   = "Allow"
        Resource = "*"
      },
    ]
  })
}

resource "aws_iam_role" "ecs_task_role" {
  name               = "${var.name}-${var.stage}-fargate-role"
  assume_role_policy = data.aws_iam_policy_document.task_execution_role_policy_document.json
}

resource "aws_iam_role_policy_attachment" "ecs_task_execution_role_container_exec" {
  role       = aws_iam_role.ecs_task_role.name
  policy_arn = aws_iam_policy.container_exec_policy.arn
}

resource "aws_security_group" "web_sg" {
  name        = "web_sg"
  description = "Allow HTTP/S traffic"
  vpc_id      = module.vpc.vpc_id

  egress {
    from_port        = 0
    to_port          = 0
    protocol         = "-1"
    cidr_blocks      = ["0.0.0.0/0"]
    ipv6_cidr_blocks = ["::/0"]
  }

  tags = {
    Name = "${var.name}-${var.stage}-web-sg"
  }
}

resource "aws_security_group_rule" "http_traffic" {
  type              = "ingress"
  from_port         = 80
  to_port           = 80
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.web_sg.id
  description = "HTTP from anywhere"
}

resource "aws_security_group_rule" "https_traffic" {
  type              = "ingress"
  from_port         = 443
  to_port           = 443
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.web_sg.id
  description = "HTTPS from anywhere"
}

resource "aws_security_group_rule" "internal_tcp_traffic" {
  type              = "ingress"
  from_port         = 0
  to_port           = 65535
  protocol          = "tcp"
  security_group_id = aws_security_group.web_sg.id
  source_security_group_id = aws_security_group.web_sg.id
  description = "All TCP traffic from other members of this SG"
}

resource "aws_security_group_rule" "internal_udp_traffic" {
  type              = "ingress"
  from_port         = 0
  to_port           = 65535
  protocol          = "udp"
  security_group_id = aws_security_group.web_sg.id
  source_security_group_id = aws_security_group.web_sg.id
  description = "All UDP traffic from other members of this SG"
}

resource "aws_service_discovery_private_dns_namespace" "service_discovery_namespace" {
  name        = "${var.name}.service.local"
  description = "Service discovery for ${var.name} project"
  vpc         = module.vpc.vpc_id
}

data "aws_secretsmanager_secret_version" "image_tag" {
  for_each = local.services
  secret_id = "/${var.name}/${var.stage}/${each.key}/tag"
}

module "service" {
  for_each = local.services
  source = "../service"

  # Globals
  stage = var.stage
  project_name = var.name
  cluster_id = aws_ecs_cluster.cluster.id  
  subnets = module.vpc.public_subnets
  security_groups = [aws_security_group.web_sg.id]
  task_execution_role_arn = aws_iam_role.ecs_task_execution_role.arn
  task_role_arn = aws_iam_role.ecs_task_role.arn
  service_discovery_namespace_id = aws_service_discovery_private_dns_namespace.service_discovery_namespace.id
  env_files = [
    {
      value = "arn:aws:s3:::${var.name}-configuration/${var.stage}/${each.key}.env"
      type = "s3"
    }
  ]
 
  # Service Variables
  task_name = each.key
  task_cpu = each.value.task_cpu
  task_memory = each.value.task_memory
  port_mappings = each.value.port_mappings
  load_balancer = each.value.load_balancer
  image_tag = data.aws_secretsmanager_secret_version.image_tag[each.key].secret_string
  
}