# Solución: Error CORS "is not allowed by Access-Control-Allow-Origin"

## ✅ Problema Identificado

**Error Original:**
```
is not allowed by Access-Control-Allow-Origin. Status code: 204
```

**Causa:** El frontend Angular (ejecutándose desde un LoadBalancer externo) intenta hacer peticiones al backend, pero el backend solo permite orígenes desde el servicio interno de Kubernetes.

## 🔍 Análisis del Problema

### Configuración Actual Problemática

1. **Frontend Environment** (`frontend/src/environments/environment.ts`):
   ```typescript
   apiUrl: 'http://a9e18297a47b04141b41419dd48bca10-9a09c2d966f29c7b.elb.us-east-1.amazonaws.com/api/v1'
   ```
   ↳ Frontend hace peticiones desde dominio de LoadBalancer

2. **Backend CORS** (antes de la corrección):
   ```go
   AllowedOrigins: []string{"http://devops-platform-frontend"}
   ```
   ↳ Solo permite peticiones desde servicio interno

3. **Resultado:** CORS rechaza peticiones cross-origin desde el navegador

## 🛠️ Solución Implementada

### 1. ✅ Configuración Flexible de Orígenes

**Archivo:** `backend/config/config.go`

**Antes:**
```go
AllowedOrigins: []string{getEnv("FRONTEND_URL", "http://localhost:4200")}
```

**Después:**
```go
AllowedOrigins: getEnvAsStringArray("ALLOWED_ORIGINS", []string{"http://localhost:4200"})
```

**Nueva función agregada:**
```go
func getEnvAsStringArray(key string, defaultValue []string) []string {
    if value := os.Getenv(key); value != "" {
        parts := strings.Split(value, ",")
        result := make([]string, 0, len(parts))
        for _, part := range parts {
            trimmed := strings.TrimSpace(part)
            if trimmed != "" {
                result = append(result, trimmed)
            }
        }
        return result
    }
    return defaultValue
}
```

### 2. ✅ CORS Middleware Mejorado

**Archivo:** `backend/middleware/auth.go`

**Características agregadas:**
```go
// Soporte para wildcards (*.elb.us-east-1.amazonaws.com)
if strings.Contains(allowedOrigin, "*") && matchesWildcard(origin, allowedOrigin) {
    allowed = true
    break
}

// Logging para debugging
if !allowed {
    println("CORS: Origin not allowed:", origin, "- Allowed origins:", strings.Join(allowedOrigins, ", "))
}
```

**Función wildcard:**
```go
func matchesWildcard(origin, pattern string) bool {
    if strings.HasPrefix(pattern, "http://*.") {
        suffix := strings.TrimPrefix(pattern, "http://*")
        return strings.HasPrefix(origin, "http://") && strings.HasSuffix(origin, suffix)
    }
    if strings.HasPrefix(pattern, "https://*.") {
        suffix := strings.TrimPrefix(pattern, "https://*")
        return strings.HasPrefix(origin, "https://") && strings.HasSuffix(origin, suffix)
    }
    return false
}
```

### 3. ✅ ConfigMap Actualizado

**Archivo:** `k8s/configmap.yaml`

**Nueva configuración:**
```yaml
ALLOWED_ORIGINS: "http://localhost:4200,http://devops-platform-frontend,http://devops-platform-frontend:80,http://devops-platform-frontend-external,https://devops-platform.yourdomain.com,http://*.elb.us-east-1.amazonaws.com,https://*.elb.us-east-1.amazonaws.com"
```

**Orígenes incluidos:**
- `http://localhost:4200` - Desarrollo local
- `http://devops-platform-frontend` - Servicio interno Kubernetes
- `http://devops-platform-frontend:80` - Servicio interno con puerto
- `http://devops-platform-frontend-external` - LoadBalancer interno
- `https://devops-platform.yourdomain.com` - Dominio personalizado
- `http://*.elb.us-east-1.amazonaws.com` - Todos los ELB HTTP
- `https://*.elb.us-east-1.amazonaws.com` - Todos los ELB HTTPS

### 4. ✅ Logging Mejorado

**Archivo:** `backend/main.go`

```go
log.Printf("Allowed CORS Origins: %v", cfg.AllowedOrigins)
```

## 🚀 Pasos para Aplicar la Solución

### 1. Reconstruir Backend
```bash
# Opción A: Script automatizado
./scripts/build-backend-image.sh

# Opción B: Manual
docker tag devops-platform/backend:latest 594671381337.dkr.ecr.us-east-1.amazonaws.com/devops-platform/backend:latest
docker push 594671381337.dkr.ecr.us-east-1.amazonaws.com/devops-platform/backend:latest
```

### 2. Aplicar Nueva Configuración
```bash
# Aplicar ConfigMap actualizado
kubectl apply -f k8s/configmap.yaml

# Forzar redespliegue del backend
kubectl rollout restart deployment/devops-platform-backend -n devops-platform
```

### 3. Verificar Configuración
```bash
# Ver logs del backend para confirmar orígenes permitidos
kubectl logs -n devops-platform -l app.kubernetes.io/component=backend

# Debería mostrar:
# Allowed CORS Origins: [http://localhost:4200 http://devops-platform-frontend ...]
```

## 🔧 Debugging CORS

### Ver Logs en Tiempo Real
```bash
kubectl logs -f -n devops-platform -l app.kubernetes.io/component=backend
```

### Probar CORS Manualmente
```bash
# Port forward del backend
kubectl port-forward -n devops-platform service/devops-platform-backend 8080:80

# Probar preflight request
curl -X OPTIONS http://localhost:8080/api/v1/environments \
  -H "Origin: http://your-frontend-domain.com" \
  -H "Access-Control-Request-Method: GET" \
  -H "Access-Control-Request-Headers: authorization" \
  -v
```

### Verificar Headers CORS
Debería retornar:
```
Access-Control-Allow-Origin: http://your-frontend-domain.com
Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS
Access-Control-Allow-Headers: Origin, Content-Type, Authorization, Accept, X-Requested-With
Access-Control-Allow-Credentials: true
```

## 🎯 Configuración de Emergencia

Si el problema persiste, usar configuración permisiva temporal:

**En `k8s/configmap.yaml`:**
```yaml
ALLOWED_ORIGINS: "*"
```

⚠️ **Nota de Seguridad:** Solo usar `*` en desarrollo. En producción usar orígenes específicos.

## 🛡️ Configuración de Producción

Para producción, configurar orígenes específicos:

```yaml
ALLOWED_ORIGINS: "https://devops-platform.yourcompany.com,https://admin.yourcompany.com"
```

## 📋 Verificación Final

### ✅ Frontend puede hacer peticiones
1. Abrir DevTools → Network
2. Hacer petición desde la aplicación Angular
3. Verificar que no hay errores CORS
4. Confirmar response exitoso

### ✅ Backend logs muestran configuración correcta
```
Starting server on port 8080
Allowed CORS Origins: [http://localhost:4200 http://devops-platform-frontend http://devops-platform-frontend:80 ...]
```

### ✅ No hay mensajes de "Origin not allowed"
Si aparecen, revisar que el origen del frontend esté incluido en la lista.

## 🔄 Mantenimiento

Para agregar nuevos orígenes:

1. Actualizar `ALLOWED_ORIGINS` en `k8s/configmap.yaml`
2. Aplicar cambios: `kubectl apply -f k8s/configmap.yaml`
3. Redesplegar backend: `kubectl rollout restart deployment/devops-platform-backend -n devops-platform`

**¡Problema de CORS resuelto!** 🎉