${jsonencode([
  {
    "name": "${name}-${image}",
    "image": "${registry}/${image}:${tag}",
    "networkMode": "awsvpc",
    "logConfiguration": {
        "logDriver": "awslogs",
        "options": {
          "awslogs-group": "${log_group}",
          "awslogs-region": "${region}",
          "awslogs-stream-prefix": "${name}-${image}"
        }
    },
    "environment": environment,
    "environmentFiles": env_files,
    "portMappings": port_mappings
  }
])}
