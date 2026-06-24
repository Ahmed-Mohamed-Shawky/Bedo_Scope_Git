import React, { useEffect, useRef, useState } from 'react';
import uPlot from 'uplot';
import 'uplot/dist/uPlot.min.css';
import './App.css';

function App() {
  const plotRef = useRef(null);
  const uplotInst = useRef(null);
  
  const [connected, setConnected] = useState(false);
  const [decimation, setDecimation] = useState(1);
  const [triggerLevel, setTriggerLevel] = useState(128);
  const [triggerEdge, setTriggerEdge] = useState('Rising');
  const [triggerMode, setTriggerMode] = useState('Continuous');
  const [fps, setFps] = useState(0);

  // Initialize uPlot
  useEffect(() => {
    if (!plotRef.current) return;

    // We will plot 1 channel (ADC A) against an index or time
    const opts = {
      width: plotRef.current.clientWidth,
      height: plotRef.current.clientHeight,
      axes: [
        { grid: { stroke: "#30363d", width: 1 } },
        { grid: { stroke: "#30363d", width: 1 } }
      ],
      scales: {
        x: { time: false },
        y: { range: [0, 255] }
      },
      series: [
        {},
        {
          stroke: "#00e5ff",
          width: 2,
          points: { show: false } // Disable points for extreme performance
        }
      ]
    };

    // Initial dummy data
    const data = [
      Array.from({ length: 4096 }, (_, i) => i),
      Array.from({ length: 4096 }, () => 128)
    ];

    uplotInst.current = new uPlot(opts, data, plotRef.current);

    // Resize handler
    const handleResize = () => {
      if (uplotInst.current && plotRef.current) {
        uplotInst.current.setSize({
          width: plotRef.current.clientWidth,
          height: plotRef.current.clientHeight
        });
      }
    };
    
    window.addEventListener('resize', handleResize);

    return () => {
      window.removeEventListener('resize', handleResize);
      if (uplotInst.current) {
        uplotInst.current.destroy();
      }
    };
  }, []);

  // Connect to C++ WebSocket Server
  useEffect(() => {
    if (!uplotInst.current) return;
    
    const ws = new WebSocket('ws://localhost:8080/ws');
    ws.binaryType = 'arraybuffer';
    
    let frameCount = 0;
    let lastTime = performance.now();

    ws.onopen = () => {
      console.log('Connected to C++ Backend');
      setConnected(true);
    };

    ws.onmessage = (event) => {
      const arrayBuffer = event.data;
      const dataView = new DataView(arrayBuffer);
      const numSamples = arrayBuffer.byteLength / 2; // 16-bit words
      
      const xData = new Float32Array(numSamples);
      const yData = new Float32Array(numSamples);
      
      for (let i = 0; i < numSamples; i++) {
        xData[i] = i;
        // The ADC data is the lower byte of the 16-bit word (from ADC A)
        // Adjust this parsing based on the actual FX3 data formatting
        yData[i] = dataView.getUint8(i * 2); 
      }

      // High-performance direct update
      uplotInst.current.setData([xData, yData]);

      // Calculate FPS
      frameCount++;
      const now = performance.now();
      if (now - lastTime >= 1000) {
        setFps(frameCount);
        frameCount = 0;
        lastTime = now;
      }
    };

    ws.onclose = () => {
      console.log('Disconnected from C++ Backend');
      setConnected(false);
    };

    return () => {
      ws.close();
    };
  }, []);

  return (
    <div className="main-layout">
      {/* LEFT SIDEBAR CONTROLS */}
      <div className="sidebar">
        <div className="brand">BEDO SCOPE</div>
        
        <div className={`status-badge ${connected ? 'connected' : 'disconnected'}`}>
          <div className="status-dot"></div>
          {connected ? 'CONNECTED TO C++' : 'DISCONNECTED'}
        </div>

        <div className="control-group">
          <label>Trigger Mode</label>
          <div style={{ display: 'flex', gap: '10px' }}>
            <button 
              className={`btn ${triggerMode === 'Continuous' ? 'active' : ''}`}
              onClick={() => setTriggerMode('Continuous')}
              style={{ flex: 1 }}
            >
              Continuous
            </button>
            <button 
              className={`btn ${triggerMode === 'Normal' ? 'active' : ''}`}
              onClick={() => setTriggerMode('Normal')}
              style={{ flex: 1 }}
            >
              Normal
            </button>
          </div>
        </div>

        <div className="control-group">
          <label>Trigger Edge</label>
          <div style={{ display: 'flex', gap: '10px' }}>
            <button 
              className={`btn ${triggerEdge === 'Rising' ? 'active' : ''}`}
              onClick={() => setTriggerEdge('Rising')}
              style={{ flex: 1 }}
            >
              Rising ↗
            </button>
            <button 
              className={`btn ${triggerEdge === 'Falling' ? 'active' : ''}`}
              onClick={() => setTriggerEdge('Falling')}
              style={{ flex: 1 }}
            >
              Falling ↘
            </button>
          </div>
        </div>

        <div className="control-group">
          <label>Trigger Level (0-255)</label>
          <div className="slider-container">
            <input 
              type="range" 
              min="0" max="255" 
              value={triggerLevel} 
              onChange={(e) => setTriggerLevel(Number(e.target.value))} 
            />
            <div className="value-display">{triggerLevel}</div>
          </div>
        </div>

        <div className="control-group" style={{ marginTop: '20px' }}>
          <label>Hardware Decimation</label>
          <div className="slider-container">
            <input 
              type="range" 
              min="1" max="100" 
              value={decimation} 
              onChange={(e) => setDecimation(Number(e.target.value))} 
            />
            <div className="value-display">{decimation}x</div>
          </div>
        </div>
      </div>

      {/* RIGHT MAIN SCOPE GRID */}
      <div className="scope-container">
        <div className="graph-wrapper">
          <div ref={plotRef} className="uplot"></div>
          
          <div className="stats-overlay">
            <div>Engine: uPlot WebGL</div>
            <div>Render FPS: {fps}</div>
            <div>Data Rate: ~ {((4096 * fps) / 1024 / 1024).toFixed(2)} MB/s</div>
          </div>
        </div>
      </div>
    </div>
  );
}

export default App;
