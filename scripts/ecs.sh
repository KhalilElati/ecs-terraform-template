#!/bin/bash

function help() {
    cat <<- EOF
Usage:
    $0 service_name start|stop

    service_name must be one following: admin, api, front, images, proxy

EOF
}

test -z $1 && help && exit 1
test -z $2 && help && exit 1

export AWS_PROFILE="lambda"
aws sts get-caller-identity
if [ "$2" == "start" ]; then \
    aws ecs update-service --service "example-${1}-development" --cluster "example-development-cluster" --desired-count "1"
elif [ "$2" == "stop" ]; then \
    aws ecs update-service --service "example-${1}-development" --cluster "example-development-cluster" --desired-count "0"
else help
fi
