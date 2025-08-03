import { Component, OnInit } from '@angular/core';
import { ParameterService } from '../services/parameter.service';
import { Parameter, ParameterFilter, ENVIRONMENTS } from '../models/parameter.model';

@Component({
  selector: 'app-parameter-list',
  templateUrl: './parameter-list.component.html',
  styleUrls: ['./parameter-list.component.css']
})
export class ParameterListComponent implements OnInit {
  parameters: Parameter[] = [];
  filteredParameters: Parameter[] = [];
  loading = false;
  error: string | null = null;
  
  // Filtros
  filter: ParameterFilter = {};
  environments = ENVIRONMENTS;
  projects: string[] = [];
  
  // Paginación
  currentPage = 1;
  pageSize = 20;
  totalPages = 0;
  totalItems = 0;
  
  // Modal para ver detalles
  selectedParameter: Parameter | null = null;
  showDetailsModal = false;
  
  // Modal para eliminar
  parameterToDelete: Parameter | null = null;
  showDeleteModal = false;

  constructor(private parameterService: ParameterService) {}

  ngOnInit(): void {
    this.loadParameters();
  }

  loadParameters(): void {
    this.loading = true;
    this.error = null;
    
    this.parameterService.listParameters(this.filter, this.currentPage, this.pageSize)
      .subscribe({
        next: (response) => {
          if (response.success && response.data) {
            this.parameters = response.data.data;
            this.filteredParameters = [...this.parameters];
            this.totalItems = response.data.total;
            this.totalPages = response.data.totalPages;
            this.currentPage = response.data.page;
            
            // Extraer proyectos únicos para el filtro
            this.extractUniqueProjects();
          } else {
            this.error = response.error || 'Error loading parameters';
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

  private extractUniqueProjects(): void {
    const projectSet = new Set(this.parameters.map(p => p.project));
    this.projects = Array.from(projectSet).sort();
  }

  applyFilter(): void {
    this.currentPage = 1;
    this.loadParameters();
  }

  clearFilter(): void {
    this.filter = {};
    this.currentPage = 1;
    this.loadParameters();
  }

  onPageChange(page: number): void {
    if (page >= 1 && page <= this.totalPages) {
      this.currentPage = page;
      this.loadParameters();
    }
  }

  getPageNumbers(): number[] {
    const pages: number[] = [];
    const maxPages = Math.min(5, this.totalPages);
    const start = Math.max(1, this.currentPage - Math.floor(maxPages / 2));
    const end = Math.min(this.totalPages, start + maxPages - 1);
    
    for (let i = start; i <= end; i++) {
      pages.push(i);
    }
    return pages;
  }

  showDetails(parameter: Parameter): void {
    this.selectedParameter = parameter;
    this.showDetailsModal = true;
  }

  closeDetailsModal(): void {
    this.selectedParameter = null;
    this.showDetailsModal = false;
  }

  confirmDelete(parameter: Parameter): void {
    this.parameterToDelete = parameter;
    this.showDeleteModal = true;
  }

  deleteParameter(): void {
    if (!this.parameterToDelete) return;

    const param = this.parameterToDelete;
    this.parameterService.deleteParameter(param.environment, param.project, param.name)
      .subscribe({
        next: (response) => {
          if (response.success) {
            this.showDeleteModal = false;
            this.parameterToDelete = null;
            this.loadParameters(); // Recargar la lista
          } else {
            this.error = response.error || 'Error deleting parameter';
          }
        },
        error: (err) => {
          this.error = 'Error connecting to server';
          console.error('Error:', err);
        }
      });
  }

  cancelDelete(): void {
    this.parameterToDelete = null;
    this.showDeleteModal = false;
  }

  getParameterTypeClass(type: string): string {
    switch (type) {
      case 'String': return 'badge bg-primary';
      case 'StringList': return 'badge bg-info';
      case 'SecureString': return 'badge bg-warning text-dark';
      default: return 'badge bg-secondary';
    }
  }

  getEnvironmentClass(env: string): string {
    switch (env) {
      case 'dev': return 'badge bg-success';
      case 'qas': return 'badge bg-warning text-dark';
      case 'prd': return 'badge bg-danger';
      default: return 'badge bg-secondary';
    }
  }

  formatDate(date: Date): string {
    return new Date(date).toLocaleString();
  }

  maskSecureValue(parameter: Parameter): string {
    if (parameter.type === 'SecureString') {
      return '••••••••';
    }
    return parameter.value;
  }

  getObjectKeys(obj: any): string[] {
    return obj ? Object.keys(obj) : [];
  }
}