// Configuration
const DEFAULT_DOWNLOAD_URL = 'SplitIt.apk';

// DOM Elements
const latestVersionText = document.getElementById('latestVersionText');
const apkSizeText = document.getElementById('apkSizeText');
const downloadApkBtn = document.getElementById('downloadApkBtn');
const btnVersionLabel = document.getElementById('btnVersionLabel');

/**
 * Loads version metadata from local version.json
 */
async function loadVersionInfo() {
  try {
    const res = await fetch('version.json');
    if (res.ok) {
      const data = await res.json();
      if (data.latestVersion) {
        latestVersionText.textContent = `Release v${data.latestVersion}`;
        btnVersionLabel.textContent = `SplitIt.apk (v${data.latestVersion})`;
      }
    }
  } catch (e) {
    console.log('Using default version info');
  }
}

document.addEventListener('DOMContentLoaded', loadVersionInfo);
