#!/bin/bash

SERVICES=("admin" "api" "front" "images" "proxy")

function help() {
    cat <<- EOF
Usage:
    $0 CLUSTER_NAME DESIRED_COUNT AWS_PROFILE
    
    CLUSTER_NAME must be either "production" or "development"
    DESIRED_COUNT must be integer >= 0
    AWS_PROFILE must be name of aws profile. Not needed if AWS_PROFILE is specified as an environment variable.

EOF
}

test -z $1 \
    && help \
    && exit 1

test -z $2 \
    && help \
    && exit 1

test -z $3 && test -z $AWS_PROFILE \
    && help \
    && exit 1

test -z $3 || export AWS_PROFILE="$3"


echo $AWS_PROFILE
aws sts get-caller-identity
for SERVICE in ${SERVICES[@]}; do
    aws ecs update-service --service "example-${SERVICE}-${1}" --cluster "example-${1}-cluster" --desired-count "$2"
done
