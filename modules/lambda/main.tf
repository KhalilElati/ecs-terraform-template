terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "4.9.0"
    }

    validation = {
      source = "articulate/validation"
    }

  }
}

provider "aws" {
  region = "eu-west-1"
  profile = var.aws_profile
}

#API Gateway Config

resource "aws_api_gateway_rest_api" "rest_api" {
  body = jsonencode({
    openapi = "3.0.1"
    info = {
      title   = "example"
      version = "1.0"
    }
  })

  name = "${var.name}-createPreview-${var.stage}-API"

  endpoint_configuration {
    types = ["REGIONAL"]
  }
}

resource "aws_api_gateway_deployment" "gateway_deployment" {
  rest_api_id = aws_api_gateway_rest_api.rest_api.id

  depends_on =["aws_api_gateway_method.gateway_method", "aws_api_gateway_integration.gateway_integration"]

  triggers = {
    redeployment = sha1(jsonencode(aws_api_gateway_rest_api.rest_api.body))
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_api_gateway_resource" "gateway_resource" {
  rest_api_id = "${aws_api_gateway_rest_api.rest_api.id}"
  parent_id   = "${aws_api_gateway_rest_api.rest_api.root_resource_id}"
  path_part   = "createPreview"
}

resource "aws_api_gateway_stage" "gateway_stage" {
  deployment_id = aws_api_gateway_deployment.gateway_deployment.id
  rest_api_id   = aws_api_gateway_rest_api.rest_api.id
  stage_name    = "example"
}

resource "aws_api_gateway_method" "gateway_method" {
  authorization = "NONE"
  http_method   = "ANY"
  resource_id   = aws_api_gateway_resource.gateway_resource.id
  rest_api_id   = aws_api_gateway_rest_api.rest_api.id
}

resource "aws_api_gateway_integration" "gateway_integration" {
  http_method = aws_api_gateway_method.gateway_method.http_method
  resource_id = aws_api_gateway_resource.gateway_resource.id
  rest_api_id = aws_api_gateway_rest_api.rest_api.id
  integration_http_method = "GET"
  type                    = "AWS_PROXY"
  uri                     = aws_lambda_function.lambda_function.invoke_arn
}



#Lambda Config
resource "aws_iam_role" "lambda_role" {  
  name = "lambda-lambdaRole-waf"  
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role_policy.json
}

data "aws_iam_policy_document" "lambda_assume_role_policy"{
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_lambda_function" "lambda_function" {
  function_name = "${var.name}-createPreview-${var.stage}-lambda"
  filename      = "${path.module}/go/function.zip" 
  source_code_hash = "11d1a77c95dd46048f4c5d76a8fc44fb7550192di" # shasum hash of base64 encoded archive
  role          = aws_iam_role.lambda_role.arn
  runtime       = "go1.x"
  handler       = "main"
  timeout       = 10
      

  lifecycle {
    ignore_changes = [
      filename,
      source_code_hash
    ]
  }

}