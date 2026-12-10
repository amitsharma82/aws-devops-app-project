import { NO_ERRORS_SCHEMA } from "@angular/core";
import { TestBed } from "@angular/core/testing";
import { provideRouter } from "@angular/router";
import { AppComponent } from "./app.component";

describe("AppComponent", () => {
  beforeEach(async () => {
    await TestBed.configureTestingModule({
      declarations: [AppComponent],
      providers: [provideRouter([])],
      // The navbar and footer are covered by their own specs.
      schemas: [NO_ERRORS_SCHEMA]
    }).compileComponents();
  });

  it("should create the app", () => {
    const fixture = TestBed.createComponent(AppComponent);
    expect(fixture.componentInstance).toBeTruthy();
  });

  it("renders the layout: navbar, router outlet and footer", () => {
    const fixture = TestBed.createComponent(AppComponent);
    fixture.detectChanges();
    const el = fixture.nativeElement as HTMLElement;
    expect(el.querySelector("app-navbar")).not.toBeNull();
    expect(el.querySelector("router-outlet")).not.toBeNull();
    expect(el.querySelector("app-footer")).not.toBeNull();
  });
});
