# ECS Fargate Microservices — Terraform Template

Production-style AWS infrastructure for running several containerised microservices on **ECS Fargate**, written as reusable Terraform modules with separate **development** and **production** environments.

![Architecture](architecture.png)

## What it provisions

| Area | Resources |
|---|---|
| Networking | Dedicated VPC per environment across 3 AZs (public + private subnet in each), VPC peering to the database VPC |
| Entry point | Internet-facing Network Load Balancer with HTTP/HTTPS listeners, ACM certificate and Route 53 records |
| Compute | ECS cluster, one Fargate service per microservice (rendered from task-definition templates), ECS Exec enabled for debugging |
| Service discovery | AWS Cloud Map private DNS namespace so services reach each other by name |
| Data | MongoDB on an EC2 instance with a persistent EBS volume, in its own peered VPC |
| Serverless | Example Lambda module (Python and Go handlers) |
| Security | Per-environment security groups, IAM task and execution roles, image tags stored in Secrets Manager, env files in S3 |

**Stack:** Terraform · AWS (ECS Fargate, ECR, NLB, VPC, Route 53, ACM, Cloud Map, EC2, EBS, Lambda, S3, Secrets Manager, IAM) · Bash

## Project layout

```
main.tf, variables.tf, locals.tf   # root module: wires everything together
modules/
  application/   # VPC, load balancer, ECS cluster, IAM, service discovery
  service/       # one Fargate service + task definition per microservice
  database/      # MongoDB EC2 instance, EBS volume, VPC peering
  lambda/        # example Lambda functions
templates/       # ECS task-definition templates per environment
scripts/
  toggle.sh      # scale every service in an environment up or down
  ecs.sh         # helpers for working with the cluster
```

## Usage

```bash
terraform init
terraform workspace select development   # or: production
terraform plan
terraform apply
```

The workspace name selects the environment; anything other than `development` or `production` is rejected by a validation check.

To scale all services in an environment (for example, to zero outside working hours):

```bash
./scripts/toggle.sh development 0 <aws-profile>
```

### Adding a service

1. Push the image to ECR.
2. Add `templates/<workspace>/<service>-task-definition.tpl` (only the image name, port mappings and log prefix need changing).
3. Add a `module "<service>"` block in `main.tf` using `./modules/service`, setting `task_cpu`, `task_memory` and `task_name` ([valid Fargate CPU/memory combinations](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/AWS_Fargate.html)).

> **State:** no remote backend is configured, so state is local. For team use, add an S3 backend with DynamoDB locking before running `apply` from more than one machine.

## Architecture Digest

#### VPC - N0
The vpc is used to isolate development and production resources. This is done for security,
better organization of the infrastructure and to avoid human error. Since the resources are
separate it is very hard for a change in staging to accidentally mess up production.

The VPC is spread over 6 subnets, 2 (1 public, 1 private) in each availability zone within a, b, c.
If one of the AZs is experiencing issues, the load balancer will automatically kill the container
and it will be deployed in another AZ which might not be having those issues. This setup makes the
application more resillient to issues with AWS.

The vpc for production uses the CIDR 10.0.0.0/16. Development uses 10.10.0.0/16. This can be configured in ./variables.tf, but beware that this action will recreate the infrastructure and will cause downtime.

The CIDR for subnets is 10.x.y.0/24. This means that there is a maximum of 252 deployments (either replicas or independent) per AZ.

#### Network Load Balancer - N1
The load balancer is used as an entrypoint to the cluster. Since containers are expected to die and get recreated a static entrypoint is needed, and since this project is not configured to autoscale that is the only purpose of this load balancer.

New containers will automatically register themselves with the LB so there is nothing to do here.

Terraform will create an ACM certificate given the domain name and attach it to the https port of the load balancer.
All traffic after passing the load balancer is http.

#### Security Group - N2
The security group is used to control network access to the containers. Each deployment has its
own network interface (ENI) that is attached to this security group. The load balancer does not
have a security group at all, so the security group attached to the proxy deployment will be used.

The security groups both in development and production allow all outbound traffic, but allow ingress
only from 443 and 80 if traffic is coming from outside the cluster. If traffic is coming from within
the cluster all ports are allowed both tcp and udp.

#### Amazon ECS - A0
The ECS cluster is only an organizative abstraction. There is nothing to say about it in this case
and the only configuration it takes is the name.

#### Amazon ECR - A1
ECR is a container registry. It is configured to allow any authenticated user of the example account to pull.

The following command can be used to obtain temporary docker credentials for ECR. It is not possible to obtain permanent credentials.
```bash
aws ecr get-login-password --region eu-west-1 --profile example | docker login --username AWS --password-stdin <AWS_ACCOUNT_ID>.dkr.ecr.eu-west-1.amazonaws.com
```

#### Deployments - A2
Deployments are all almost carbon copies of each other, their configuration only changes in the template as described above.
One special mention is the proxy deployment, which has the load balancer attached to it. Other deployments can not be reached from outside the security group.

In order to open a shell to any of the containers the following command can be used:
```bash
aws ecs execute-command \
  --region eu-west-1 \
  --cluster example-${WORKSPACE}-cluster \
  --task ${TASK_ID} \
  --container example-proxy \
  --command /bin/sh \
  --interactive --profile example
```
The task ID can be obtained in the AWS console.

#### Project Repository
Each project repository has it's own CI file, which is virtually the same in all of them,
with notable mention of the API that has an extra step to pull the app_config.yml file 
from S3 as mentioned in the CI section below. The main difference between each repo CI workflow
is the component name defined in the variables section.

#### S3 bucket - CI2
The s3 bucket has the environment variables for each service in development and production. It also
stores the app\_config.yml file for the api. See CI section below for convention.

#### Secretsmanager
For each service and for each environment there is a secret in secretsmanager at the following convention:
/example/{production,development/{service\_name}/tag.

This secret only stores the image tag to be used and is used by terraform on each deployment. For the moment
this is only useful to keep the terraform configuration as general as possible, but in the future this could
help in semantic versioning of docker images if it needs to be implemented.

## CI

Each push to the repository will trigger a development deployment, while a tag push with convention 'v.\*' will trigger a production deployment.
Deployment workflows for both environments are exactly the same. They only differ in naming, which chooses the cluster and service environment,
as well as the file to be pulled from S3.

Each service has it's env file in s3://example-configuration/{production,development}/{service\_name}.env
These files should never be empty, even if the service doesn't need any environment variables and they need
to have at least one valid bash environment variable defined. e.g SOMEVAR=0

After CI has built the docker image it will push it to ECR and trigger an ECS update.
