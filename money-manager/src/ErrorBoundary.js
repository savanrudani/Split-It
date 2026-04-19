import React from 'react';

class ErrorBoundary extends React.Component {
  constructor(props) {
    super(props);
    this.state = { hasError: false, error: null, errorInfo: null };
  }

  static getDerivedStateFromError(error) {
    // Update state so the next render will show the fallback UI.
    return { hasError: true };
  }

  componentDidCatch(error, errorInfo) {
    this.setState({ error, errorInfo });
    console.error("Self-Healing: App crashed, attempting silent recovery...", error);

    try {
      const now = Date.now();
      const lastRetry = parseInt(sessionStorage.getItem('lastErrorRetry') || '0');
      
      // Silent Recovery Logic: Always try to reload
      // Only stop if we are crashing more than once every 3 seconds (extreme loop)
      if (now - lastRetry > 3000) {
        sessionStorage.setItem('lastErrorRetry', now.toString());
        // Small delay to let the user see the "Reconnecting" state instead of a white flicker
        setTimeout(() => {
          window.location.reload();
        }, 500);
      } else {
        console.warn("Infinite crash loop detected. Stopping automatic reloads.");
      }
    } catch (_) {
      window.location.reload();
    }
  }

  render() {
    if (this.state.hasError) {
      // SILENT FALLBACK: Just show a clean loading screen
      // The user will think the app is just refreshing/syncing
      return (
        <div style={{
          display: 'flex', flexDirection: 'column', alignItems: 'center', justifyContent: 'center',
          height: '100vh', backgroundColor: '#F7F8FC', fontFamily: 'system-ui, sans-serif'
        }}>
          {/* A simple, elegant spinner */}
          <div style={{
            width: '40px', height: '40px', border: '3px solid #E2E8F0',
            borderTop: '3px solid #667EEA', borderRadius: '50%',
            animation: 'spin 1s linear infinite'
          }} />
          <p style={{ marginTop: '20px', color: '#718096', fontSize: '15px', fontWeight: '500' }}>
            Synchronizing...
          </p>
          <style>{`
            @keyframes spin { 0% { transform: rotate(0deg); } 100% { transform: rotate(360deg); } }
          `}</style>
          
          {/* Diagnostic info hidden at bottom, accessible only if specifically looking for it */}
          <div style={{ position: 'fixed', bottom: 10, opacity: 0.05, fontSize: '8px' }}>
            {this.state.error?.toString()}
          </div>
        </div>
      );
    }

    return this.props.children;
  }
}

export default ErrorBoundary;
