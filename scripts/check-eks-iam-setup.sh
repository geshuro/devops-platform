#!/bin/bash
# Script para verificar la configuración de IAM y EKS para el backend de DevOps Platform

set -e

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Variables
CLUSTER_NAME="devops-platform-cluster"
REGION="us-east-1"
ACCOUNT_ID="594671381337"
ROLE_NAME="DevOpsPlatformBackendRole"
NAMESPACE="devops-platform"
SERVICE_ACCOUNT="devops-platform-backend"

echo "🔍 Verificando configuración de EKS e IAM para DevOps Platform Backend..."
echo "========================================================================="

# Función para verificar comandos requeridos
check_prerequisites() {
    echo -e "\n${YELLOW}📋 Verificando prerrequisitos...${NC}"
    
    commands=("aws" "kubectl" "jq")
    for cmd in "${commands[@]}"; do
        if command -v $cmd &> /dev/null; then
            echo -e "✅ $cmd está instalado"
        else
            echo -e "❌ $cmd no está instalado. Por favor instálalo antes de continuar."
            exit 1
        fi
    done
}

# Función para verificar la configuración de AWS CLI
check_aws_config() {
    echo -e "\n${YELLOW}🔑 Verificando configuración de AWS CLI...${NC}"
    
    if aws sts get-caller-identity &> /dev/null; then
        CURRENT_ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
        CURRENT_USER=$(aws sts get-caller-identity --query Arn --output text)
        echo -e "✅ AWS CLI configurado correctamente"
        echo -e "   Account ID: $CURRENT_ACCOUNT"
        echo -e "   Usuario/Role: $CURRENT_USER"
        
        if [ "$CURRENT_ACCOUNT" != "$ACCOUNT_ID" ]; then
            echo -e "${YELLOW}⚠️  Warning: Account ID actual ($CURRENT_ACCOUNT) no coincide con el esperado ($ACCOUNT_ID)${NC}"
        fi
    else
        echo -e "❌ AWS CLI no está configurado correctamente"
        exit 1
    fi
}

# Función para verificar el cluster EKS
check_eks_cluster() {
    echo -e "\n${YELLOW}🏗️  Verificando cluster EKS...${NC}"
    
    if aws eks describe-cluster --name $CLUSTER_NAME --region $REGION &> /dev/null; then
        echo -e "✅ Cluster EKS '$CLUSTER_NAME' existe"
        
        # Verificar OIDC provider
        OIDC_ISSUER=$(aws eks describe-cluster --name $CLUSTER_NAME --region $REGION --query 'cluster.identity.oidc.issuer' --output text)
        OIDC_ID=$(echo $OIDC_ISSUER | sed 's|https://oidc.eks.us-east-1.amazonaws.com/id/||')
        echo -e "   OIDC Issuer: $OIDC_ISSUER"
        echo -e "   OIDC ID: $OIDC_ID"
        
        # Verificar si el OIDC provider existe
        if aws iam list-open-id-connect-providers | jq -r '.OpenIDConnectProviderList[].Arn' | grep -q "$OIDC_ID"; then
            echo -e "✅ OIDC Identity Provider configurado"
        else
            echo -e "❌ OIDC Identity Provider NO configurado"
            echo -e "   Ejecuta: aws iam create-open-id-connect-provider --url $OIDC_ISSUER --client-id-list sts.amazonaws.com"
        fi
    else
        echo -e "❌ Cluster EKS '$CLUSTER_NAME' no existe o no es accesible"
        exit 1
    fi
}

# Función para verificar el rol IAM
check_iam_role() {
    echo -e "\n${YELLOW}👤 Verificando rol IAM...${NC}"
    
    if aws iam get-role --role-name $ROLE_NAME &> /dev/null; then
        echo -e "✅ Rol IAM '$ROLE_NAME' existe"
        
        # Verificar trust policy
        TRUST_POLICY=$(aws iam get-role --role-name $ROLE_NAME --query 'Role.AssumeRolePolicyDocument')
        echo -e "   Trust Policy configurada"
        
        # Verificar políticas adjuntadas
        ATTACHED_POLICIES=$(aws iam list-attached-role-policies --role-name $ROLE_NAME --query 'AttachedPolicies[].PolicyName' --output text)
        if [ -n "$ATTACHED_POLICIES" ]; then
            echo -e "✅ Políticas adjuntadas: $ATTACHED_POLICIES"
        else
            echo -e "❌ No hay políticas adjuntadas al rol"
        fi
        
        # Verificar políticas inline
        INLINE_POLICIES=$(aws iam list-role-policies --role-name $ROLE_NAME --query 'PolicyNames' --output text)
        if [ -n "$INLINE_POLICIES" ]; then
            echo -e "✅ Políticas inline: $INLINE_POLICIES"
        fi
        
    else
        echo -e "❌ Rol IAM '$ROLE_NAME' no existe"
        echo -e "   Crear rol con: aws iam create-role --role-name $ROLE_NAME --assume-role-policy-document file://iam-trust-policy.json"
        echo -e "   Adjuntar política con: aws iam put-role-policy --role-name $ROLE_NAME --policy-name SSMPolicy --policy-document file://iam-ssm-policy.json"
    fi
}

# Función para verificar la configuración de kubectl
check_kubectl_config() {
    echo -e "\n${YELLOW}⚙️  Verificando configuración de kubectl...${NC}"
    
    if kubectl cluster-info &> /dev/null; then
        echo -e "✅ kubectl configurado correctamente"
        CURRENT_CONTEXT=$(kubectl config current-context)
        echo -e "   Contexto actual: $CURRENT_CONTEXT"
        
        # Verificar namespace
        if kubectl get namespace $NAMESPACE &> /dev/null; then
            echo -e "✅ Namespace '$NAMESPACE' existe"
        else
            echo -e "❌ Namespace '$NAMESPACE' no existe"
            echo -e "   Crear con: kubectl create namespace $NAMESPACE"
        fi
        
        # Verificar service account
        if kubectl get serviceaccount $SERVICE_ACCOUNT -n $NAMESPACE &> /dev/null; then
            echo -e "✅ ServiceAccount '$SERVICE_ACCOUNT' existe"
            
            # Verificar anotación del rol IAM
            ROLE_ARN=$(kubectl get serviceaccount $SERVICE_ACCOUNT -n $NAMESPACE -o jsonpath='{.metadata.annotations.eks\.amazonaws\.com/role-arn}')
            if [ -n "$ROLE_ARN" ]; then
                echo -e "✅ ServiceAccount tiene anotación de rol IAM: $ROLE_ARN"
            else
                echo -e "❌ ServiceAccount NO tiene anotación de rol IAM"
                echo -e "   Configurar con: kubectl annotate serviceaccount $SERVICE_ACCOUNT -n $NAMESPACE eks.amazonaws.com/role-arn=arn:aws:iam::$ACCOUNT_ID:role/$ROLE_NAME"
            fi
        else
            echo -e "❌ ServiceAccount '$SERVICE_ACCOUNT' no existe"
            echo -e "   Crear con: kubectl apply -f k8s/serviceaccount.yaml"
        fi
    else
        echo -e "❌ kubectl no está configurado correctamente para el cluster"
        echo -e "   Configurar con: aws eks update-kubeconfig --region $REGION --name $CLUSTER_NAME"
    fi
}

# Función para verificar el deployment del backend
check_backend_deployment() {
    echo -e "\n${YELLOW}🚀 Verificando deployment del backend...${NC}"
    
    if kubectl get deployment devops-platform-backend -n $NAMESPACE &> /dev/null; then
        echo -e "✅ Deployment 'devops-platform-backend' existe"
        
        # Verificar estado de los pods
        READY_PODS=$(kubectl get deployment devops-platform-backend -n $NAMESPACE -o jsonpath='{.status.readyReplicas}')
        DESIRED_PODS=$(kubectl get deployment devops-platform-backend -n $NAMESPACE -o jsonpath='{.spec.replicas}')
        
        if [ "$READY_PODS" = "$DESIRED_PODS" ]; then
            echo -e "✅ Pods listos: $READY_PODS/$DESIRED_PODS"
        else
            echo -e "❌ Pods NOT ready: ${READY_PODS:-0}/$DESIRED_PODS"
            
            # Mostrar logs de pods con problemas
            echo -e "\n${YELLOW}📋 Logs de pods con problemas:${NC}"
            kubectl get pods -n $NAMESPACE -l app.kubernetes.io/component=backend --field-selector=status.phase!=Running
            kubectl logs -n $NAMESPACE -l app.kubernetes.io/component=backend --tail=10
        fi
    else
        echo -e "❌ Deployment 'devops-platform-backend' no existe"
        echo -e "   Crear con: kubectl apply -f k8s/backend-deployment.yaml"
    fi
}

# Función para probar el health check
test_health_check() {
    echo -e "\n${YELLOW}🏥 Probando health check...${NC}"
    
    # Port forward para probar localmente
    echo -e "Configurando port-forward..."
    kubectl port-forward -n $NAMESPACE service/devops-platform-backend 8080:80 &
    PORT_FORWARD_PID=$!
    sleep 5
    
    # Probar health check
    if curl -f http://localhost:8080/health &> /dev/null; then
        echo -e "✅ Health check responde correctamente"
        RESPONSE=$(curl -s http://localhost:8080/health)
        echo -e "   Respuesta: $RESPONSE"
    else
        echo -e "❌ Health check no responde"
    fi
    
    # Limpiar port-forward
    kill $PORT_FORWARD_PID 2>/dev/null || true
}

# Función principal
main() {
    check_prerequisites
    check_aws_config
    check_eks_cluster
    check_iam_role
    check_kubectl_config
    check_backend_deployment
    test_health_check
    
    echo -e "\n${GREEN}✅ Verificación completada!${NC}"
    echo -e "\nSi encontraste errores, sigue las instrucciones proporcionadas para resolverlos."
}

# Ejecutar función principal
main "$@"