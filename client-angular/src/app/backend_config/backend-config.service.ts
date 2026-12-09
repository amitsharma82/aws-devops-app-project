import { Injectable } from '@angular/core';

@Injectable({
  providedIn: 'root'
})
export class BackendConfigService {
  readonly nodeApiBaseUrl = '/api';
  readonly booksApiBaseUrl = '/webapi';
}
