import { Routes } from '@angular/router';
import { EditarTextoComponent } from './components/editar-texto/editar-texto';

export const routes: Routes = [
  { path: '', redirectTo: 'editar-texto', pathMatch: 'full' },
  { path: 'editar-texto', component: EditarTextoComponent },
  { path: '**', redirectTo: 'editar-texto' }
];
