package config

import (
	"os"
	"strconv"
	"strings"
)

// Config contiene la configuración de la aplicación
type Config struct {
	Port            string
	AWSRegion       string
	AWSAccountID    string
	BasicAuthUser   string
	BasicAuthPass   string
	AllowedOrigins  []string
	ParameterPrefix string
}

// LoadConfig carga la configuración desde variables de entorno
func LoadConfig() *Config {
	return &Config{
		Port:            getEnv("PORT", "8080"),
		AWSRegion:       getEnv("AWS_REGION", "us-east-1"),
		AWSAccountID:    getEnv("AWS_ACCOUNT_ID", "594671381337"),
		BasicAuthUser:   getEnv("BASIC_AUTH_USER", "admin"),
		BasicAuthPass:   getEnv("BASIC_AUTH_PASS", "admin123"),
		AllowedOrigins:  getEnvAsStringArray("ALLOWED_ORIGINS", []string{"http://localhost:4200"}),
		ParameterPrefix: getEnv("PARAMETER_PREFIX", "/devops-platform"),
	}
}

// getEnv obtiene una variable de entorno con un valor por defecto
func getEnv(key, defaultValue string) string {
	if value := os.Getenv(key); value != "" {
		return value
	}
	return defaultValue
}

// getEnvAsInt obtiene una variable de entorno como entero con un valor por defecto
func getEnvAsInt(key string, defaultValue int) int {
	if value := os.Getenv(key); value != "" {
		if intValue, err := strconv.Atoi(value); err == nil {
			return intValue
		}
	}
	return defaultValue
}

// getEnvAsStringArray obtiene una variable de entorno como array de strings separado por comas
func getEnvAsStringArray(key string, defaultValue []string) []string {
	if value := os.Getenv(key); value != "" {
		// Dividir por comas y limpiar espacios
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
