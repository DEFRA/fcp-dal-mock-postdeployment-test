# fcp-dal-mock-postdeployment-test

Checks that the [DAL upstream services mock](https://github.com/DEFRA/fcp-dal-upstream-services-mock)'s schemata still
match the behaviour of the KITS endpoints they describe. It runs the upstream half of the mock's contract tests from the
CDP Portal, against KITS (the `upgrade` env), through the mock deployed to `dev`.

- [What it does](#what-it-does)
- [What it doesn't check](#what-it-doesnt-check)
- [Running on CDP](#running-on-cdp)
- [Running locally](#running-locally)
- [Code quality checks](#code-quality-checks)
- [Licence](#licence)

## What it does

1. Asks the deployed mock for its version (`GET /health`).
2. Downloads the mock's repository at that version from GitHub. The contract test scripts and config live in the mock's
   `test/contract` folder, so the suite always tests with the ones that match the deployed schemata. This is why the
   suite's proxy allows `api.github.com` and `codeload.github.com` in `dev`.
3. Runs the mock's `test/contract/check-schema.sh` for each KITS internal gateway schema, with:
   - `CONTRACT_RUNNER=local`, as the suite can't start containers
   - `CONTRACT_READ_ONLY=true`, so nothing that could change data in KITS is sent
   - `KITS_INTERNAL_URL` set to the deployed mock's `/proxy/internal/extapi` route, which needs no developer API key from
     inside CDP
4. Publishes an Allure report of the results to the Portal. The run fails if any schema fails.

## What it doesn't check

- The KITS external gateway schemas (`person-external`, `permissions`), which need a Defra ID login, and the Hitachi
  `payments` schema, which needs a Hitachi client secret and calls Hitachi directly rather than through the mock.
- The mock's `email-validation` schema, which `check-schema.sh` can't check against KITS yet.
- Anything that writes to KITS (see the mock's `test/contract/README.md`).
- Successful responses for most identifiers: the example identifiers default to the mock's own synthetic test data,
  which KITS doesn't know, so most checks are of KITS's "not found" responses.

## Running on CDP

Run the suite from the [CDP Portal](https://portal.cdp-int.defra.cloud/test-suites) in `dev`; it refuses to run
anywhere else, as only `dev`'s mock proxies to KITS. The Portal always runs the latest build, which is published when a
change is merged to `main`.

These environment variables change what it runs:

| Variable           | Default                                                                                                |
| :----------------- | :----------------------------------------------------------------------------------------------------- |
| `CONTRACT_SCHEMAS` | `bank authenticate internal-user land notifications organisation person reference-data siti-agri`      |
| `MOCK_REF`         | the version from the mock's `/health`; set it to test with another tag or branch of the mock's scripts |
| `MOCK_URL`         | `https://fcp-dal-upstream-services-mock.${ENVIRONMENT}.cdp-int.defra.cloud`                            |

## Running locally

Build the image, then run it against a local mock (`docker compose up` in the mock's repository), which answers for
KITS itself, as the local mock can't reach KITS:

```bash
docker build -t fcp-dal-mock-postdeployment-test .
docker run --rm --network host --entrypoint npm \
  -e MOCK_URL=http://localhost:3100 \
  -e KITS_INTERNAL_URL=http://localhost:3100/extapi \
  -e MOCK_REF=main \
  fcp-dal-mock-postdeployment-test test
```

`npm run report` then builds the Allure report in `allure-report`.

## Code quality checks

After installing the development dependencies, run `npm run check` locally before opening a pull
request. CI runs the same code quality checks.

ShellCheck must also be installed locally.

## Licence

THIS INFORMATION IS LICENSED UNDER THE CONDITIONS OF THE OPEN GOVERNMENT LICENCE found at:

<http://www.nationalarchives.gov.uk/doc/open-government-licence/version/3>

The following attribution statement MUST be cited in your products and applications when using this information.

> Contains public sector information licensed under the Open Government licence v3

### About the licence

The Open Government Licence (OGL) was developed by the Controller of Her Majesty's Stationery Office (HMSO) to enable
information providers in the public sector to license the use and re-use of their information under a common open
licence.

It is designed to encourage use and re-use of information freely and flexibly, with only a few conditions.
