#!/bin/bash

# Script para desplegar la aplicación en EKS
# Uso: ./scripts/deploy.sh [environment] [tag]

set -e

# Configuración
ENVIRONMENT=${1:-dev}
TAG=${2:-latest}
AWS_ACCOUNT_ID="594671381337"
AWS_REGION="us-east-1"
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}🚀 Deploying DevOps Platform to EKS (${ENVIRONMENT})...${NC}"

# Verificar que estamos en el directorio correcto
if [ ! -d "k8s" ]; then
    echo -e "${RED}❌ Error: k8s directory not found. Please run this script from the project root.${NC}"
    exit 1
fi

# Verificar que kubectl está configurado
if ! kubectl cluster-info >/dev/null 2>&1; then
    echo -e "${RED}❌ Error: kubectl is not configured or cluster is not accessible.${NC}"
    exit 1
fi

# Verificar conexión a ECR
echo -e "${YELLOW}🔍 Verifying ECR images...${NC}"
if ! aws ecr describe-images --repository-name devops-platform/backend --image-ids imageTag=${TAG} --region ${AWS_REGION} >/dev/null 2>&1; then
    echo -e "${RED}❌ Error: Backend image with tag '${TAG}' not found in ECR.${NC}"
    echo -e "${YELLOW}💡 Run './scripts/build-and-push.sh ${TAG}' first.${NC}"
    exit 1
fi

if ! aws ecr describe-images --repository-name devops-platform/frontend --image-ids imageTag=${TAG} --region ${AWS_REGION} >/dev/null 2>&1; then
    echo -e "${RED}❌ Error: Frontend image with tag '${TAG}' not found in ECR.${NC}"
    echo -e "${YELLOW}💡 Run './scripts/build-and-push.sh ${TAG}' first.${NC}"
    exit 1
fi

# Crear namespace si no existe
echo -e "${YELLOW}📦 Creating namespace...${NC}"
kubectl apply -f k8s/namespace.yaml

# Aplicar ConfigMap y Secrets
echo -e "${YELLOW}⚙️  Applying configuration...${NC}"
kubectl apply -f k8s/configmap.yaml
kubectl apply -f k8s/secret.yaml

# Aplicar ServiceAccount y RBAC
echo -e "${YELLOW}🔐 Applying service account and RBAC...${NC}"
kubectl apply -f k8s/serviceaccount.yaml

# Aplicar NetworkPolicies
echo -e "${YELLOW}🛡️  Applying network policies...${NC}"
kubectl apply -f k8s/network-policy.yaml

# Aplicar PodDisruptionBudgets
echo -e "${YELLOW}🛡️  Applying pod disruption budgets...${NC}"
kubectl apply -f k8s/pod-disruption-budget.yaml

# Actualizar las imágenes en los deployments
echo -e "${YELLOW}🔄 Updating deployment images...${NC}"
sed "s|594671381337.dkr.ecr.us-east-1.amazonaws.com/devops-platform/backend:latest|${ECR_REGISTRY}/devops-platform/backend:${TAG}|g" k8s/backend-deployment.yaml | kubectl apply -f -
sed "s|594671381337.dkr.ecr.us-east-1.amazonaws.com/devops-platform/frontend:latest|${ECR_REGISTRY}/devops-platform/frontend:${TAG}|g" k8s/frontend-deployment.yaml | kubectl apply -f -

# Aplicar Services
echo -e "${YELLOW}🌐 Applying services...${NC}"
kubectl apply -f k8s/backend-service.yaml
kubectl apply -f k8s/frontend-service.yaml

# Aplicar HPA
echo -e "${YELLOW}📈 Applying horizontal pod autoscalers...${NC}"
kubectl apply -f k8s/hpa.yaml

# Aplicar Ingress (opcional)
if [ -f "k8s/ingress.yaml" ]; then
    echo -e "${YELLOW}🌍 Applying ingress...${NC}"
    kubectl apply -f k8s/ingress.yaml
fi

# Esperar a que los deployments estén listos
echo -e "${YELLOW}⏳ Waiting for deployments to be ready...${NC}"
kubectl wait --for=condition=available --timeout=300s deployment/devops-platform-backend -n devops-platform
kubectl wait --for=condition=available --timeout=300s deployment/devops-platform-frontend -n devops-platform

# Mostrar estado del despliegue
echo -e "${GREEN}✅ Deployment completed successfully!${NC}"
echo -e "${BLUE}📊 Deployment status:${NC}"
kubectl get pods -n devops-platform
echo
kubectl get services -n devops-platform
echo

# Obtener URL del servicio
FRONTEND_URL=$(kubectl get service devops-platform-frontend-external -n devops-platform -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || echo "LoadBalancer not ready yet")
if [ "$FRONTEND_URL" != "LoadBalancer not ready yet" ] && [ ! -z "$FRONTEND_URL" ]; then
    echo -e "${GREEN}🌐 Frontend URL: http://${FRONTEND_URL}${NC}"
else
    echo -e "${YELLOW}⏳ LoadBalancer is still provisioning. Check again in a few minutes with:${NC}"
    echo -e "${BLUE}kubectl get service devops-platform-frontend-external -n devops-platform${NC}"
fi

BACKEND_URL=$(kubectl get service devops-platform-backend-external -n devops-platform -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || echo "LoadBalancer not ready yet")
if [ "$BACKEND_URL" != "LoadBalancer not ready yet" ] && [ ! -z "$BACKEND_URL" ]; then
    echo -e "${GREEN}🔧 Backend URL: http://${BACKEND_URL}/health${NC}"
fi

echo -e "${GREEN}🎉 Deployment to ${ENVIRONMENT} environment completed!${NC}"

# Mostrar comandos útiles
echo -e "${BLUE}📝 Useful commands:${NC}"
echo -e "${YELLOW}  Monitor pods:${NC} kubectl get pods -n devops-platform -w"
echo -e "${YELLOW}  View logs:${NC} kubectl logs -f deployment/devops-platform-backend -n devops-platform"
echo -e "${YELLOW}  Scale backend:${NC} kubectl scale deployment devops-platform-backend --replicas=3 -n devops-platform"
echo -e "${YELLOW}  Delete deployment:${NC} kubectl delete namespace devops-platform"