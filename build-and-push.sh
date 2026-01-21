#!/bin/bash

# Build and Push Docker Image to Docker Hub
# Usage: ./build-and-push.sh
# Environment variables:
#   DOCKERHUB_USERNAME - Your Docker Hub username (default: quanluonluon)
#   IMAGE_NAME - Image name (default: library-manager-php)
#   VERSION - Image version/tag (default: latest)

set -e  # Exit on error

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
DOCKERHUB_USERNAME=${DOCKERHUB_USERNAME:-"quanluonluon"}
IMAGE_NAME=${IMAGE_NAME:-"library-manager-php"}
VERSION=${VERSION:-"latest"}

FULL_IMAGE_NAME="${DOCKERHUB_USERNAME}/${IMAGE_NAME}:${VERSION}"

echo -e "${GREEN}Building Docker image: ${FULL_IMAGE_NAME}${NC}"

# Check if Docker is running
if ! docker info > /dev/null 2>&1; then
    echo -e "${RED}Error: Docker is not running. Please start Docker and try again.${NC}"
    exit 1
fi

# Build the image for linux/amd64 platform (required for EC2)
echo -e "${YELLOW}Building image for linux/amd64 platform...${NC}"
docker build --platform linux/amd64 -t "${FULL_IMAGE_NAME}" .

if [ $? -ne 0 ]; then
    echo -e "${RED}Error: Docker build failed.${NC}"
    exit 1
fi

echo -e "${GREEN}Build successful!${NC}"

# Ask for confirmation before pushing
# read -p "Do you want to push to Docker Hub? (y/N): " -n 1 -r
# echo
# if [[ ! $REPLY =~ ^[Yy]$ ]]; then
#     echo -e "${YELLOW}Build complete. Image not pushed.${NC}"
#     echo -e "To push manually, run: ${GREEN}docker push ${FULL_IMAGE_NAME}${NC}"
#     exit 0
# fi

# # Check if logged in to Docker Hub
# if ! docker info | grep -q "Username"; then
#     echo -e "${YELLOW}Not logged in to Docker Hub. Please login first:${NC}"
#     echo -e "${GREEN}docker login${NC}"
#     exit 1
# fi

# Push the image
echo -e "${YELLOW}Pushing image to Docker Hub...${NC}"
docker push "${FULL_IMAGE_NAME}"

if [ $? -ne 0 ]; then
    echo -e "${RED}Error: Docker push failed.${NC}"
    exit 1
fi

echo -e "${GREEN}Successfully pushed ${FULL_IMAGE_NAME} to Docker Hub!${NC}"
echo -e "Image URL: ${GREEN}https://hub.docker.com/r/${DOCKERHUB_USERNAME}/${IMAGE_NAME}${NC}"

