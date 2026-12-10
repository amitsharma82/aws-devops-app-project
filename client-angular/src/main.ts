import { provideZoneChangeDetection } from "@angular/core";
import { platformBrowser } from "@angular/platform-browser";

import { AppModule } from "./app/app.module";

// Angular 21+ is zoneless, and v22 components default to OnPush. This app
// sets plain fields in subscribe() callbacks and expects the view to update,
// so it keeps zone-based change detection and every component sets
// changeDetection: ChangeDetectionStrategy.Eager (the old default).
platformBrowser()
  .bootstrapModule(AppModule, { applicationProviders: [provideZoneChangeDetection()] })
  .catch(err => console.error(err));
