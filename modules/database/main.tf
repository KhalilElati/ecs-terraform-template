data "aws_region" "current" {}

data "aws_vpc" "peer_vpc" {
    id = var.peer_vpc_id
}

module "vpc" {
  source = "terraform-aws-modules/vpc/aws"

  name = "${var.name}-${var.stage}-vpc"
  cidr = "${var.vpc_cidr_prefix}.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  enable_dhcp_options = true
  dhcp_options_domain_name = "${var.name}.service.local"

  azs             = [ local.az ]
  private_subnets = ["${var.vpc_cidr_prefix}.1.0/24"]
  public_subnets  = ["${var.vpc_cidr_prefix}.11.0/24"]

}

resource "aws_vpc_peering_connection" "peering_connection" {
  peer_vpc_id   = data.aws_vpc.peer_vpc.id
  vpc_id        = module.vpc.vpc_id
}

resource "aws_route" "route_to_peer" {
  for_each = local.local_public_route_table_id_map
  route_table_id = each.value
  destination_cidr_block = data.aws_vpc.peer_vpc.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.peering_connection.id
}

resource "aws_route" "route_from_peer" {
  for_each = local.peer_public_route_table_id_map
  route_table_id = each.value
  destination_cidr_block = module.vpc.vpc_cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.peering_connection.id
}

data "aws_ami" "ubuntu" {
  most_recent = true

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-focal-20.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  owners = ["099720109477"]
}

resource "aws_security_group" "database_sg" {
  name        = "${var.stage}-database_sg"
  description = "Allow outbound traffic to anywhere"
  vpc_id      = module.vpc.vpc_id

  egress {
    from_port        = 0
    to_port          = 0
    protocol         = "-1"
    cidr_blocks      = ["0.0.0.0/0"]
    ipv6_cidr_blocks = ["::/0"]
  }

  tags = {
    Name = "${var.name}-server-sg"
  }
}

resource "aws_security_group_rule" "database_traffic_sgr" {
  type              = "ingress"
  from_port         = 27017
  to_port           = 27017
  protocol          = "tcp"
  cidr_blocks       = ["${data.aws_vpc.peer_vpc.cidr_block}"]
  security_group_id = aws_security_group.database_sg.id
  description = "mongo traffic from peer vpc"
}

resource "aws_security_group_rule" "ssh_traffic_sgr" {
  type              = "ingress"
  from_port         = 22
  to_port           = 22
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.database_sg.id
  description = "ssh traffic from anywhere"
}

resource "aws_network_interface" "eni" {
  subnet_id   = module.vpc.public_subnets[0]
  security_groups = [ aws_security_group.database_sg.id ]

  tags = {
    Name = "${var.name}-eni"
  }
}

resource "aws_key_pair" "key" {
  key_name   = "${var.stage}-database-ssh-key"
  public_key = var.ssh_key
}

resource "aws_instance" "instance" {
  # ami           = data.aws_ami.ubuntu.id
  ami           = "ami-00e849472e03ee462"
  instance_type = "t3.micro"
  key_name = aws_key_pair.key.key_name
  user_data_base64 = local.user_data

  network_interface {
    network_interface_id = aws_network_interface.eni.id
    device_index         = 0
  }

  tags = {
    Name = "${var.name}-${var.stage}-server"
  }
}

resource "aws_volume_attachment" "database_data_attachment" {
  device_name = "/dev/sdh"
  volume_id   = var.data_volume_id
  instance_id = aws_instance.instance.id
}

resource "aws_eip" "eip" {
  instance = aws_instance.instance.id
  vpc      = true
}

data "aws_route53_zone" "route53_zone" {
  name         = "${var.domain_name}."
  private_zone = false
}

resource "aws_route53_record" "domain_record" {
  zone_id = data.aws_route53_zone.route53_zone.zone_id
  name    = "${var.name}-${var.stage}"
  type    = "CNAME"
  ttl     = "1"

  records        = [ resource.aws_network_interface.eni.private_dns_name ]
}
