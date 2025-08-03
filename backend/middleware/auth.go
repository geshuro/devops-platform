package middleware

import (
	"encoding/base64"
	"net/http"
	"strings"

	"github.com/gin-gonic/gin"
)

// BasicAuth middleware para autenticación básica
func BasicAuth(username, password string) gin.HandlerFunc {
	return func(c *gin.Context) {
		auth := c.GetHeader("Authorization")
		if auth == "" {
			c.Header("WWW-Authenticate", `Basic realm="Restricted"`)
			c.JSON(http.StatusUnauthorized, gin.H{
				"success": false,
				"error":   "Authorization required",
			})
			c.Abort()
			return
		}

		if !strings.HasPrefix(auth, "Basic ") {
			c.JSON(http.StatusUnauthorized, gin.H{
				"success": false,
				"error":   "Invalid authorization type",
			})
			c.Abort()
			return
		}

		payload, err := base64.StdEncoding.DecodeString(auth[6:])
		if err != nil {
			c.JSON(http.StatusUnauthorized, gin.H{
				"success": false,
				"error":   "Invalid authorization format",
			})
			c.Abort()
			return
		}

		pair := strings.SplitN(string(payload), ":", 2)
		if len(pair) != 2 || pair[0] != username || pair[1] != password {
			c.Header("WWW-Authenticate", `Basic realm="Restricted"`)
			c.JSON(http.StatusUnauthorized, gin.H{
				"success": false,
				"error":   "Invalid credentials",
			})
			c.Abort()
			return
		}

		c.Next()
	}
}

// CORS middleware personalizado
func CORS(allowedOrigins []string) gin.HandlerFunc {
	return func(c *gin.Context) {
		origin := c.Request.Header.Get("Origin")

		// Verificar si el origen está permitido
		allowed := false
		for _, allowedOrigin := range allowedOrigins {
			if allowedOrigin == "*" {
				allowed = true
				break
			}
			// Exact match
			if origin == allowedOrigin {
				allowed = true
				break
			}
			// Wildcard matching for AWS ELB domains
			if strings.Contains(allowedOrigin, "*") && matchesWildcard(origin, allowedOrigin) {
				allowed = true
				break
			}
		}

		if allowed {
			c.Header("Access-Control-Allow-Origin", origin)
		} else {
			// Log para debugging
			println("CORS: Origin not allowed:", origin, "- Allowed origins:", strings.Join(allowedOrigins, ", "))
		}

		c.Header("Access-Control-Allow-Methods", "GET, POST, PUT, DELETE, OPTIONS")
		c.Header("Access-Control-Allow-Headers", "Origin, Content-Type, Authorization, Accept, X-Requested-With")
		c.Header("Access-Control-Allow-Credentials", "true")

		if c.Request.Method == "OPTIONS" {
			c.AbortWithStatus(http.StatusNoContent)
			return
		}

		c.Next()
	}
}

// matchesWildcard verifica si el origin coincide con un patrón wildcard
func matchesWildcard(origin, pattern string) bool {
	// Simple wildcard matching for AWS ELB domains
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
