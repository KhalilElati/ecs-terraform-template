locals {
  az = "${data.aws_region.current.name}a"
  user_data = base64encode(file(var.user_data_path))
  local_public_route_table_id_map = {for idx, val in module.vpc.public_route_table_ids: idx => val}
  peer_public_route_table_id_map = {for idx, val in var.peer_route_table_ids: idx => val}
}