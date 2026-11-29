# GHCR Image Release Evidence

## Release Information

- Date: 2026-11-29
- Repository: Alaia1023/TASK-Docker-DevOps
- Branch: main
- Release commit: e238653158062f4227615f7dd58149b09b954f43
- GitHub Actions workflow: TASK Docker CI
- Workflow run: #4
- Workflow result: Success
- Total duration: 5m 14s

## Published Container Images

Both Docker images were successfully published to GitHub Container Registry (GHCR).

| Image | Registry | Tag | Digest |
|---|---|---|---|
| API | ghcr.io/alaia1023/task-api | e238653158062f4227615f7dd58149b09b954f43 | sha256:a4bf918124c4f1c8f8487f06867a180df00112b995f4661986c0c2c436872438 |
| Web | ghcr.io/alaia1023/task-web | e238653158062f4227615f7dd58149b09b954f43 | sha256:e80833fb62d99deba80246f7967e1150b55dbdb8d3392faa9553e9858fd460bc |

## CI Results

All three GitHub Actions jobs completed successfully:

- Laravel Backend Tests: Success
- Flutter Tests: Success
- Docker Image Build: Success

The Docker Image Build job completed the following release operations:

- Built the Laravel API image.
- Built the Flutter Web and Nginx image.
- Scanned both images with Docker Scout.
- Published both images to GHCR.
- Retrieved and recorded both image digests.

## Vulnerability Scan Results

Docker Scout results for the published images:

| Image | Critical | High | Medium | Low |
|---|---:|---:|---:|---:|
| API | 0 | 2 | 0 | 1 |
| Web | 0 | 1 | 0 | 1 |

The images were published successfully despite the remaining reported vulnerabilities. These findings are documented and must not be interpreted as vulnerability-free images.

## Workflow Warnings

GitHub Actions reported Node.js 20 deprecation warnings for actions used by the workflow. These were warnings and did not cause the workflow to fail.

## Evidence Source

GitHub Actions run:
https://github.com/Alaia1023/TASK-Docker-DevOps/actions/runs/46295637299

The GHCR Image Release summary displayed both image tags and their complete SHA-256 digests.

