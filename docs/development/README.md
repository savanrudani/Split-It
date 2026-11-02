# Development & Operational Runbooks

This directory contains concrete, actionable guides for building, testing, debugging, and deploying SpiltPay.

## Operational Index

1. [**Environment Setup (`setup.md`)**](./setup.md)
   - Prerequisites, SDK paths, Android Studio setup, Firebase CLI, and device ADB configuration.
2. [**Testing Guide (`testing.md`)**](./testing.md)
   - Static analysis rules (`flutter analyze`), unit verification, and physical device validation matrices.
3. [**Debugging Runbook (`debugging.md`)**](./debugging.md)
   - ADB logcat filtering, window focus verification, screenshot capture, and Firestore stream inspection.
4. [**Deployment Guide (`deployment.md`)**](./deployment.md)
   - Release APK compilation (`assembleRelease`), architecture targeting (`android-arm64`), ADB installation, and Firebase function deployment.
