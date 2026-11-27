// Configuration
const REPO_OWNER = 'savanrudani';
const REPO_NAME = 'spiltpay';
const GITHUB_API_URL = `https://api.github.com/repos/${REPO_OWNER}/${REPO_NAME}/releases/latest`;
const DEFAULT_DOWNLOAD_URL = `https://github.com/${REPO_OWNER}/${REPO_NAME}/releases/latest/download/app-release.apk`;

// DOM Elements
const latestVersionText = document.getElementById('latestVersionText');
const apkSizeText = document.getElementById('apkSizeText');
const downloadApkBtn = document.getElementById('downloadApkBtn');
const btnVersionLabel = document.getElementById('btnVersionLabel');

/**
 * Format bytes to readable megabytes
 */
function formatBytes(bytes) {
  if (!bytes || bytes === 0) return '~22 MB';
  const mb = bytes / (1024 * 1024);
  return `${mb.toFixed(1)} MB`;
}

/**
 * Generate QR code on the landing page
 */
function generateQRCode(url) {
  const qrContainer = document.getElementById('qrcode');
  if (!qrContainer) return;
  qrContainer.innerHTML = '';
  
  if (typeof QRCode !== 'undefined') {
    new QRCode(qrContainer, {
      text: url,
      width: 140,
      height: 140,
      colorDark: '#050505',
      colorLight: '#ffffff',
      correctLevel: QRCode.CorrectLevel.M
    });
  }
}

/**
 * Fetch latest release from GitHub API
 */
async function fetchLatestRelease() {
  let targetDownloadUrl = DEFAULT_DOWNLOAD_URL;

  try {
    const response = await fetch(GITHUB_API_URL);
    if (!response.ok) {
      throw new Error(`GitHub API returned status ${response.status}`);
    }

    const data = await response.json();
    const tag = data.tag_name || 'v1.0.1';

    // Find the APK asset
    const apkAsset = data.assets && data.assets.find(asset => asset.name.endsWith('.apk'));
    
    if (apkAsset) {
      targetDownloadUrl = apkAsset.browser_download_url;
      apkSizeText.textContent = formatBytes(apkAsset.size);
    }

    // Update UI elements
    latestVersionText.textContent = `Release ${tag}`;
    btnVersionLabel.textContent = `Build (${tag})`;
    downloadApkBtn.href = targetDownloadUrl;

  } catch (error) {
    console.warn('Could not fetch latest release from GitHub API (using fallback defaults):', error);
    downloadApkBtn.href = targetDownloadUrl;
  } finally {
    generateQRCode(targetDownloadUrl);
  }
}

// Initialize on page load
document.addEventListener('DOMContentLoaded', () => {
  fetchLatestRelease();
});
