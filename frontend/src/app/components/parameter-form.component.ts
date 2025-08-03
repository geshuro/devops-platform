import { Component, OnInit } from '@angular/core';
import { ActivatedRoute, Router } from '@angular/router';
import { ParameterService } from '../services/parameter.service';
import { ParameterRequest, ENVIRONMENTS, PARAMETER_TYPES } from '../models/parameter.model';

@Component({
  selector: 'app-parameter-form',
  templateUrl: './parameter-form.component.html',
  styleUrls: ['./parameter-form.component.css']
})
export class ParameterFormComponent implements OnInit {
  parameter: ParameterRequest = {
    name: '',
    value: '',
    type: 'String',
    description: '',
    environment: 'dev',
    project: '',
    tags: {}
  };

  isEditMode = false;
  loading = false;
  submitting = false;
  error: string | null = null;

  environments = ENVIRONMENTS;
  parameterTypes = PARAMETER_TYPES;

  // Para editar parámetros existentes
  originalEnvironment = '';
  originalProject = '';
  originalName = '';

  // Tags management
  newTagKey = '';
  newTagValue = '';

  constructor(
    private route: ActivatedRoute,
    private router: Router,
    private parameterService: ParameterService
  ) {}

  ngOnInit(): void {
    // Verificar si estamos en modo edición
    const environment = this.route.snapshot.params['environment'];
    const project = this.route.snapshot.params['project'];
    const name = this.route.snapshot.params['name'];

    if (environment && project && name) {
      this.isEditMode = true;
      this.originalEnvironment = environment;
      this.originalProject = project;
      this.originalName = name;
      this.loadParameter();
    }
  }

  loadParameter(): void {
    this.loading = true;
    this.error = null;

    this.parameterService.getParameter(this.originalEnvironment, this.originalProject, this.originalName)
      .subscribe({
        next: (response) => {
          if (response.success && response.data) {
            const param = response.data;
            this.parameter = {
              name: param.name,
              value: param.value,
              type: param.type,
              description: param.description,
              environment: param.environment,
              project: param.project,
              tags: param.tags || {}
            };
          } else {
            this.error = response.error || 'Error loading parameter';
          }
          this.loading = false;
        },
        error: (err) => {
          this.error = 'Error connecting to server';
          this.loading = false;
          console.error('Error:', err);
        }
      });
  }

  onSubmit(): void {
    if (!this.validateForm()) {
      return;
    }

    this.submitting = true;
    this.error = null;

    if (this.isEditMode) {
      this.updateParameter();
    } else {
      this.createParameter();
    }
  }

  private validateForm(): boolean {
    if (!this.parameter.name.trim()) {
      this.error = 'Parameter name is required';
      return false;
    }

    if (!this.parameter.project.trim()) {
      this.error = 'Project is required';
      return false;
    }

    if (!this.parameter.value.trim()) {
      this.error = 'Parameter value is required';
      return false;
    }

    // Validar nombre del parámetro (no debe contener espacios ni caracteres especiales)
    const nameRegex = /^[a-zA-Z0-9_-]+$/;
    if (!nameRegex.test(this.parameter.name)) {
      this.error = 'Parameter name can only contain letters, numbers, underscores and hyphens';
      return false;
    }

    // Validar nombre del proyecto
    const projectRegex = /^[a-zA-Z0-9_-]+$/;
    if (!projectRegex.test(this.parameter.project)) {
      this.error = 'Project name can only contain letters, numbers, underscores and hyphens';
      return false;
    }

    return true;
  }

  private createParameter(): void {
    this.parameterService.createParameter(this.parameter)
      .subscribe({
        next: (response) => {
          if (response.success) {
            this.router.navigate(['/parameters']);
          } else {
            this.error = response.error || 'Error creating parameter';
          }
          this.submitting = false;
        },
        error: (err) => {
          this.error = 'Error connecting to server';
          this.submitting = false;
          console.error('Error:', err);
        }
      });
  }

  private updateParameter(): void {
    this.parameterService.updateParameter(
      this.originalEnvironment, 
      this.originalProject, 
      this.originalName, 
      this.parameter
    ).subscribe({
      next: (response) => {
        if (response.success) {
          this.router.navigate(['/parameters']);
        } else {
          this.error = response.error || 'Error updating parameter';
        }
        this.submitting = false;
      },
      error: (err) => {
        this.error = 'Error connecting to server';
        this.submitting = false;
        console.error('Error:', err);
      }
    });
  }

  addTag(): void {
    if (this.newTagKey.trim() && this.newTagValue.trim()) {
      if (!this.parameter.tags) {
        this.parameter.tags = {};
      }
      this.parameter.tags[this.newTagKey.trim()] = this.newTagValue.trim();
      this.newTagKey = '';
      this.newTagValue = '';
    }
  }

  removeTag(key: string): void {
    if (this.parameter.tags) {
      delete this.parameter.tags[key];
    }
  }

  getTagKeys(): string[] {
    return this.parameter.tags ? Object.keys(this.parameter.tags) : [];
  }

  cancel(): void {
    this.router.navigate(['/parameters']);
  }

  onTypeChange(): void {
    // Si el tipo cambia a SecureString y no hay valor, limpiar el campo
    if (this.parameter.type === 'SecureString' && !this.isEditMode) {
      // No hacer nada especial para nuevos parámetros SecureString
    }
  }
}