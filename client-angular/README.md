# Angular client

## Development server

Run `npm start` to start the client at `http://localhost:4200/`. API requests
use `proxy.conf.json` while developing.

## Build

Run `npm run build` to create the production bundle in `dist/client/`.

## Unit tests

Run `npm test` to execute the unit tests with Vitest. The test environment is
provided by jsdom; Chrome is not required.

This project does not currently define an end-to-end browser test suite.
