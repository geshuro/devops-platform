import { NgModule } from '@angular/core';
import { RouterModule, Routes } from '@angular/router';
import { ParameterListComponent } from './components/parameter-list.component';
import { ParameterFormComponent } from './components/parameter-form.component';

const routes: Routes = [
  { path: '', redirectTo: '/parameters', pathMatch: 'full' },
  { path: 'parameters', component: ParameterListComponent },
  { path: 'create-parameter', component: ParameterFormComponent },
  { path: 'edit-parameter/:environment/:project/:name', component: ParameterFormComponent },
  { path: '**', redirectTo: '/parameters' }
];

@NgModule({
  imports: [RouterModule.forRoot(routes)],
  exports: [RouterModule]
})
export class AppRoutingModule { }