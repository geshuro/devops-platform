package main

import (
	"log"
	"os"

	"br-devops-platform/backend/config"
	"br-devops-platform/backend/handlers"
	"br-devops-platform/backend/middleware"
	"br-devops-platform/backend/services"

	"github.com/gin-gonic/gin"
	"github.com/joho/godotenv"
)

func main() {
	// Cargar variables de entorno desde .env si existe
	if err := godotenv.Load(); err != nil {
		log.Println("No .env file found")
	}

	// Cargar configuración
	cfg := config.LoadConfig()

	// Crear servicio de parámetros
	parameterService, err := services.NewParameterService(cfg.AWSRegion, cfg.ParameterPrefix)
	if err != nil {
		log.Printf("Warning: Failed to create parameter service: %v", err)
		log.Println("Application will start without AWS connectivity - only health check will be available")
	}

	// Crear handlers
	parameterHandler := handlers.NewParameterHandler(parameterService)

	// Configurar Gin
	if os.Getenv("GIN_MODE") == "release" {
		gin.SetMode(gin.ReleaseMode)
	}

	router := gin.Default()

	// Configurar middlewares
	router.Use(gin.Logger())
	router.Use(gin.Recovery())
	router.Use(middleware.CORS(cfg.AllowedOrigins))

	// Rutas públicas
	router.GET("/health", parameterHandler.HealthCheck)

	// Rutas protegidas con autenticación básica
	api := router.Group("/api/v1")
	api.Use(middleware.BasicAuth(cfg.BasicAuthUser, cfg.BasicAuthPass))
	{
		// Rutas de parámetros
		parameters := api.Group("/parameters")
		{
			parameters.POST("", parameterHandler.CreateParameter)
			parameters.GET("", parameterHandler.ListParameters)
			parameters.GET("/:environment/:project/:name", parameterHandler.GetParameter)
			parameters.PUT("/:environment/:project/:name", parameterHandler.UpdateParameter)
			parameters.DELETE("/:environment/:project/:name", parameterHandler.DeleteParameter)
			parameters.GET("/:environment/:project/:name/history", parameterHandler.GetParameterHistory)
		}

		// Rutas de información
		api.GET("/environments", func(c *gin.Context) {
			c.JSON(200, gin.H{
				"success": true,
				"data":    []string{"dev", "qas", "prd"},
			})
		})

		api.GET("/parameter-types", func(c *gin.Context) {
			c.JSON(200, gin.H{
				"success": true,
				"data":    []string{"String", "StringList", "SecureString"},
			})
		})
	}

	// Iniciar servidor
	log.Printf("Starting server on port %s", cfg.Port)
	log.Printf("AWS Region: %s", cfg.AWSRegion)
	log.Printf("AWS Account ID: %s", cfg.AWSAccountID)
	log.Printf("Parameter Prefix: %s", cfg.ParameterPrefix)
	log.Printf("Allowed CORS Origins: %v", cfg.AllowedOrigins)

	if err := router.Run(":" + cfg.Port); err != nil {
		log.Fatalf("Failed to start server: %v", err)
	}
}
