import { Injectable } from '@angular/core';
import { HttpClient, HttpHeaders, HttpParams } from '@angular/common/http';
import { Observable } from 'rxjs';
import { environment } from '../../environments/environment';
import { 
  Parameter, 
  ParameterRequest, 
  ParameterFilter, 
  APIResponse, 
  PaginatedResponse 
} from '../models/parameter.model';

@Injectable({
  providedIn: 'root'
})
export class ParameterService {
  private apiUrl = environment.apiUrl;
  private headers: HttpHeaders;

  constructor(private http: HttpClient) {
    // Configurar autenticación básica
    const auth = btoa(`${environment.basicAuth.username}:${environment.basicAuth.password}`);
    this.headers = new HttpHeaders({
      'Authorization': `Basic ${auth}`,
      'Content-Type': 'application/json'
    });
  }

  // Crear un nuevo parámetro
  createParameter(parameter: ParameterRequest): Observable<APIResponse> {
    return this.http.post<APIResponse>(
      `${this.apiUrl}/parameters`,
      parameter,
      { headers: this.headers }
    );
  }

  // Actualizar un parámetro existente
  updateParameter(environment: string, project: string, name: string, parameter: ParameterRequest): Observable<APIResponse> {
    return this.http.put<APIResponse>(
      `${this.apiUrl}/parameters/${environment}/${project}/${name}`,
      parameter,
      { headers: this.headers }
    );
  }

  // Obtener un parámetro específico
  getParameter(environment: string, project: string, name: string): Observable<APIResponse<Parameter>> {
    return this.http.get<APIResponse<Parameter>>(
      `${this.apiUrl}/parameters/${environment}/${project}/${name}`,
      { headers: this.headers }
    );
  }

  // Listar parámetros con filtros opcionales
  listParameters(filter?: ParameterFilter, page: number = 1, pageSize: number = 20): Observable<APIResponse<PaginatedResponse<Parameter>>> {
    let params = new HttpParams()
      .set('page', page.toString())
      .set('pageSize', pageSize.toString());

    if (filter?.environment) {
      params = params.set('environment', filter.environment);
    }
    if (filter?.project) {
      params = params.set('project', filter.project);
    }
    if (filter?.name) {
      params = params.set('name', filter.name);
    }

    return this.http.get<APIResponse<PaginatedResponse<Parameter>>>(
      `${this.apiUrl}/parameters`,
      { headers: this.headers, params }
    );
  }

  // Eliminar un parámetro
  deleteParameter(environment: string, project: string, name: string): Observable<APIResponse> {
    return this.http.delete<APIResponse>(
      `${this.apiUrl}/parameters/${environment}/${project}/${name}`,
      { headers: this.headers }
    );
  }

  // Obtener historial de un parámetro
  getParameterHistory(environment: string, project: string, name: string): Observable<APIResponse<Parameter[]>> {
    return this.http.get<APIResponse<Parameter[]>>(
      `${this.apiUrl}/parameters/${environment}/${project}/${name}/history`,
      { headers: this.headers }
    );
  }

  // Obtener lista de entornos disponibles
  getEnvironments(): Observable<APIResponse<string[]>> {
    return this.http.get<APIResponse<string[]>>(
      `${this.apiUrl}/environments`,
      { headers: this.headers }
    );
  }

  // Obtener tipos de parámetros disponibles
  getParameterTypes(): Observable<APIResponse<string[]>> {
    return this.http.get<APIResponse<string[]>>(
      `${this.apiUrl}/parameter-types`,
      { headers: this.headers }
    );
  }

  // Verificar estado del servicio
  healthCheck(): Observable<APIResponse> {
    return this.http.get<APIResponse>('/health');
  }
}