import { Injectable } from '@angular/core';
import { HttpClient, HttpParams } from '@angular/common/http';
import { BackendConfigService } from '../backend_config/backend-config.service';

@Injectable({
  providedIn: 'root'
})
export class BookService {
  private readonly booksUrl: string;

  constructor(private http: HttpClient, config: BackendConfigService) {
    this.booksUrl = `${config.booksApiBaseUrl}/books`;
  }

  getAllBooks() {
    return this.http.get<any>(this.booksUrl);
  }

  get(id: number) {
    return this.http.get(`${this.booksUrl}/${id}`);
  }

  create(data: object) {
    return this.http.post(this.booksUrl, data);
  }

  update(id: number, data: object) {
    return this.http.put(`${this.booksUrl}/${id}`, data);
  }

  delete(id: number) {
    return this.http.delete(`${this.booksUrl}/${id}`);
  }

  deleteAll() {
    return this.http.delete(this.booksUrl);
  }

  findByTitle(title: string) {
    const params = new HttpParams().set('title', title);
    return this.http.get(this.booksUrl, { params });
  }

  getPublished() {
    return this.http.get(`${this.booksUrl}/published`);
  }
}
