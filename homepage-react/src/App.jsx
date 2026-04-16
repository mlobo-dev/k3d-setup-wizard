import React, { useState, useEffect } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { 
  Activity, Shield, Gamepad2, Globe, Cpu, Zap, ExternalLink, 
  LayoutGrid, Joystick, Terminal, Database, Server, ChevronRight,
  Monitor, Rocket, BarChart3, Lock, Menu, X
} from 'lucide-react';
import ParticleBackground from './ParticleBackground';

// --- Components ---

const Nav = ({ activeTab, setActiveTab }) => {
  const [scrolled, setScrolled] = useState(false);

  useEffect(() => {
    const handleScroll = () => setScrolled(window.scrollY > 20);
    window.addEventListener('scroll', handleScroll);
    return () => window.removeEventListener('scroll', handleScroll);
  }, []);

  return (
    <nav className={`fixed top-0 left-0 right-0 z-50 flex items-center justify-between px-4 sm:px-8 py-4 sm:py-6 transition-all duration-300 ${scrolled ? 'backdrop-blur-xl bg-black/60 border-b border-white/10 shadow-2xl' : 'backdrop-blur-md bg-black/20 border-b border-white/5'}`}>
      <div className="flex items-center gap-2 sm:gap-3 cursor-pointer shrink-0" onClick={() => setActiveTab('landing')}>
        <div className="bg-primary rounded-lg sm:rounded-xl p-1.5 sm:p-2 shadow-[0_0_20px_rgba(153,69,255,0.4)]">
          <Cpu className="text-white" size={18} sm={20} />
        </div>
      </div>
      
      <div className="flex gap-1 sm:gap-2 p-1 rounded-xl sm:rounded-2xl bg-white/5 border border-white/10 backdrop-blur-md">
         <button 
          onClick={() => setActiveTab('infra')}
          className={`flex items-center gap-1.5 sm:gap-2 px-3 sm:px-5 py-1.5 sm:py-2 rounded-lg sm:rounded-xl transition-all ${activeTab === 'infra' ? 'bg-primary text-white shadow-lg' : 'text-white/40 hover:text-white/70'}`}
         >
           <Server size={14} sm={16} />
           <span className="text-[10px] sm:text-xs font-bold uppercase tracking-wider">Infra</span>
         </button>
         <button 
          onClick={() => setActiveTab('games')}
          className={`flex items-center gap-1.5 sm:gap-2 px-3 sm:px-5 py-1.5 sm:py-2 rounded-lg sm:rounded-xl transition-all ${activeTab === 'games' ? 'bg-secondary text-black shadow-lg' : 'text-white/40 hover:text-white/70'}`}
         >
           <Joystick size={14} sm={16} />
           <span className="text-[10px] sm:text-xs font-bold uppercase tracking-wider">Play</span>
         </button>
      </div>

      <div className="hidden md:flex items-center gap-2 px-4 py-2 rounded-full bg-white/5 border border-white/10 text-[10px] font-mono text-secondary uppercase">
        <div className="h-1.5 w-1.5 rounded-full bg-secondary animate-pulse"></div>
        Cluster_v3.1_Ready
      </div>
    </nav>
  );
};

const Card = ({ title, icon: Icon, link, description, color, tags, stats }) => (
  <motion.a
    href={link}
    target="_blank"
    rel="noopener noreferrer"
    whileHover={{ scale: 1.02, y: -5 }}
    whileTap={{ scale: 0.98 }}
    className="glass group relative flex flex-col h-full overflow-hidden rounded-[1.5rem] sm:rounded-[2rem] p-6 sm:p-8 transition-all hover:bg-white/[0.07]"
  >
    <div className="absolute -right-12 -top-12 h-40 w-40 rounded-full blur-[80px] transition-all group-hover:blur-[60px] opacity-20" style={{ backgroundColor: color }}></div>
    
    <div className="flex items-start justify-between">
      <div className="rounded-xl sm:rounded-2xl p-3 sm:p-4 bg-white/5 border border-white/10" style={{ color }}>
        <Icon size={24} sm={28} />
      </div>
      <div className="flex flex-col items-end gap-1 sm:gap-2 text-right">
        <ExternalLink size={16} sm={18} className="text-white/20 group-hover:text-white/80 transition-colors" />
        {stats && <span className="text-[9px] sm:text-[10px] font-mono text-white/30 uppercase">{stats}</span>}
      </div>
    </div>

    <div className="mt-6 sm:mt-8 flex-grow">
      <h3 className="text-xl sm:text-2xl font-bold text-white group-hover:text-primary transition-colors">{title}</h3>
      <p className="mt-2 sm:mt-3 text-white/50 leading-relaxed text-xs sm:text-sm">{description}</p>
    </div>

    <div className="mt-5 sm:mt-6 pt-5 sm:pt-6 border-t border-white/5 flex flex-wrap gap-1.5 sm:gap-2">
      {tags && tags.map(tag => (
        <span key={tag} className="text-[8px] sm:text-[9px] px-2 py-0.5 sm:py-1 rounded-md bg-white/5 border border-white/10 text-white/40 uppercase tracking-widest font-medium italic">{tag}</span>
      ))}
    </div>
  </motion.a>
);

// --- Views ---

const LandingView = ({ onNavigate }) => (
  <motion.div 
    initial={{ opacity: 0 }}
    animate={{ opacity: 1 }}
    exit={{ opacity: 0 }}
    className="relative pt-24 sm:pt-32 pb-16 sm:pb-20"
  >
    <div className="max-w-4xl mx-auto text-center px-4 sm:px-6">
      <motion.div
        initial={{ scale: 0.9, opacity: 0 }}
        animate={{ scale: 1, opacity: 1 }}
        transition={{ duration: 0.8, ease: "easeOut" }}
      >
        <span className="inline-block px-3 py-1 mb-4 sm:mb-6 rounded-full bg-primary/10 border border-primary/20 text-primary text-[10px] sm:text-xs font-bold uppercase tracking-[0.2em]">
          Next-Gen Computing Lab
        </span>
        <h1 className="text-4xl sm:text-6xl md:text-8xl font-black text-white leading-[1.1] sm:leading-none tracking-tighter mb-6 sm:mb-8">
          OWN YOUR <br />
          <span className="bg-gradient-to-r from-primary via-accent to-secondary bg-clip-text text-transparent italic">INFRASTRUCTURE</span>
        </h1>
      </motion.div>

      <motion.p 
        initial={{ opacity: 0, y: 20 }}
        animate={{ opacity: 0.6, y: 0 }}
        transition={{ delay: 0.4 }}
        className="text-base sm:text-lg md:text-xl text-white mb-8 sm:mb-12 max-w-2xl mx-auto font-light leading-relaxed px-4"
      >
        A professional-grade Kubernetes cluster self-hosted at the edge. 
        Zero compromise on speed, full control over your data.
      </motion.p>

      <motion.div 
        initial={{ opacity: 0, y: 20 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ delay: 0.6 }}
        className="flex flex-col sm:flex-row gap-3 sm:gap-4 justify-center px-6"
      >
        <button 
          onClick={() => onNavigate('infra')}
          className="group w-full sm:w-auto flex items-center justify-center gap-3 px-8 sm:px-10 py-4 sm:py-5 rounded-xl sm:rounded-2xl bg-primary text-white font-bold text-sm sm:text-lg hover:shadow-[0_0_30px_rgba(153,69,255,0.5)] transition-all"
        >
          <Terminal size={18} sm={20} />
          MANAGE CLUSTER
          <ChevronRight size={16} sm={18} className="group-hover:translate-x-1 transition-transform" />
        </button>
        <button 
          onClick={() => onNavigate('games')}
          className="group w-full sm:w-auto flex items-center justify-center gap-3 px-8 sm:px-10 py-4 sm:py-5 rounded-xl sm:rounded-2xl glass border-white/10 text-white font-bold text-sm sm:text-lg hover:bg-white/10 transition-all"
        >
          <Gamepad2 size={18} sm={20} />
          ENTER ARCADE
        </button>
      </motion.div>

      {/* Quick Status Bar */}
      <motion.div 
        initial={{ opacity: 0 }}
        animate={{ opacity: 1 }}
        transition={{ delay: 1 }}
        className="mt-16 sm:mt-20 grid grid-cols-2 md:grid-cols-4 gap-3 sm:gap-4 px-4"
      >
        {[
          { label: 'Latency', val: '2ms', icon: Zap },
          { label: 'Uptime', val: '99.9%', icon: Activity },
          { label: 'Security', val: 'AES-256', icon: Shield },
          { label: 'Nodes', val: '3 Online', icon: Server },
        ].map((item, i) => (
          <div key={i} className="p-3 sm:p-4 rounded-xl sm:rounded-2xl border border-white/5 bg-white/[0.02] flex flex-col items-center">
             <item.icon size={14} sm={16} className="text-primary/50 mb-1.5 sm:mb-2" />
             <span className="text-[8px] sm:text-[10px] text-white/30 uppercase tracking-widest">{item.label}</span>
             <span className="text-sm sm:text-md font-bold text-white/80">{item.val}</span>
          </div>
        ))}
      </motion.div>
    </div>
  </motion.div>
);

const App = () => {
  const [activeTab, setActiveTab] = useState('landing');
  const domain = window.location.hostname || "server.yourdomain.com";
  
  const infraServices = [
    {
      title: "Grafana",
      icon: BarChart3,
      link: `https://grafana.${domain}`,
      description: "Comprehensive monitoring system for real-time cluster health and performance metrics.",
      color: "#F46036",
      tags: ["Monitoring", "Prometheus"],
      stats: "Live Health"
    },
    {
      title: "Harbor",
      icon: Shield,
      link: `https://harbor.${domain}`,
      description: "Private cloud-native registry to store, scan and manage your application images securely.",
      color: "#00C2FF",
      tags: ["Registry", "Vulnerability Scan"],
      stats: "Verified SSL"
    },
    {
      title: "Cloud Storage",
      icon: Database,
      link: `https://arcade.${domain}`, // Replace with MinIO URL if available
      description: "Distributed object storage with S3 compatibility for all persistent data.",
      color: "#FFE66D",
      tags: ["S3", "MinIO", "Velero"],
      stats: "AES Encrypted"
    }
  ];

  const gamesServices = [
    {
      title: "The Arcade",
      icon: Joystick,
      link: `https://arcade.${domain}`,
      description: "Next-gen retro gaming engine. Experience SNES, NES and PlayStation 1 in high fidelity.",
      color: "#9945FF",
      tags: ["Emulator", "Web3 Arcade"],
      stats: "Multi-Engine"
    },
    {
      title: "DOOM Web",
      icon: Rocket,
      link: `https://doom.${domain}`,
      description: "The father of FPS. Battle the demons of Mars directly from your web dashboard.",
      color: "#FF0032",
      tags: ["Classic", "Action"],
      stats: "Zero Lag"
    },
    {
      title: "Super Mario",
      icon: Gamepad2,
      link: `https://mario.${domain}`,
      description: "Legendary platformer hosted on high-performance containers. Level 1-1 awaits.",
      color: "#14F195",
      tags: ["Nintendo", "Speedrun"],
      stats: "High Score: 0"
    }
  ];

  return (
    <div className="relative min-h-screen w-full bg-[#0a0a0a] text-white font-sans selection:bg-primary/30 overflow-x-hidden">
      <ParticleBackground />

      <Nav activeTab={activeTab} setActiveTab={setActiveTab} />

      {/* Content */}
      <div className="relative z-10 mx-auto max-w-7xl px-4 sm:px-8 pt-16 sm:pt-20">
        <AnimatePresence mode="wait">
          {activeTab === 'landing' && (
            <LandingView onNavigate={setActiveTab} key="landing" />
          )}

          {activeTab === 'infra' && (
            <motion.div
              key="infra"
              initial={{ opacity: 0, x: 20 }}
              animate={{ opacity: 1, x: 0 }}
              exit={{ opacity: 0, x: -20 }}
              className="pt-16 sm:pt-24 pb-16 sm:pb-20"
            >
              <div className="flex flex-col md:flex-row justify-between items-start md:items-end mb-10 sm:mb-16 gap-6 sm:gap-8">
                <div className="px-2">
                  <h2 className="text-3xl sm:text-5xl md:text-6xl font-black uppercase italic tracking-tighter leading-none">Infrastructure <br /><span className="text-primary">Control Center</span></h2>
                  <p className="mt-3 sm:mt-4 text-white/50 max-w-xl text-sm sm:text-base">Deep integration with Prometheus and Velero for an autonomous and resilient computing environment.</p>
                </div>
                <div className="flex gap-2 sm:gap-4 px-2">
                  <div className="px-3 sm:px-4 py-1.5 sm:py-2 rounded-lg sm:rounded-xl bg-white/5 border border-white/10 text-[9px] sm:text-xs font-mono text-white/40">K8S_1.31.5</div>
                  <div className="px-3 sm:px-4 py-1.5 sm:py-2 rounded-lg sm:rounded-xl bg-white/5 border border-white/10 text-[9px] sm:text-xs font-mono text-white/40">PROXMOX_LB</div>
                </div>
              </div>
              <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6 sm:gap-8 px-2 sm:px-0">
                {infraServices.map((service, i) => <Card key={i} {...service} />)}
              </div>
            </motion.div>
          )}

          {activeTab === 'games' && (
            <motion.div
              key="games"
              initial={{ opacity: 0, x: 20 }}
              animate={{ opacity: 1, x: 0 }}
              exit={{ opacity: 0, x: -20 }}
              className="pt-16 sm:pt-24 pb-16 sm:pb-20"
            >
              <div className="flex flex-col md:flex-row justify-between items-start md:items-end mb-10 sm:mb-16 gap-6 sm:gap-8">
                <div className="px-2">
                  <h2 className="text-3xl sm:text-5xl md:text-6xl font-black uppercase italic tracking-tighter text-secondary leading-none">Cyberpunk <br /><span className="text-white">Arcade Hub</span></h2>
                  <p className="mt-3 sm:mt-4 text-white/50 max-w-xl text-sm sm:text-base">A decentralized collection of retro classics running on low-latency edge nodes.</p>
                </div>
                <div className="text-left md:text-right px-2">
                  <span className="block text-[8px] sm:text-[10px] uppercase tracking-widest text-white/30 mb-2">Active Sessions</span>
                  <div className="flex gap-1 justify-start md:justify-end">
                    {[1,2,3,4].map(v => <div key={v} className="h-4 w-1 rounded-full bg-secondary/50"></div>)}
                    <div className="h-4 w-1 rounded-full bg-white/10"></div>
                  </div>
                </div>
              </div>
              <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6 sm:gap-8 px-2 sm:px-0">
                {gamesServices.map((service, i) => <Card key={i} {...service} />)}
              </div>
            </motion.div>
          )}
        </AnimatePresence>
      </div>

      {/* Global Footer */}
      <footer className="relative z-10 mx-auto max-w-7xl px-4 sm:px-8 pb-10 sm:pb-12 pt-10 sm:pt-12 border-t border-white/5 text-white/20 flex flex-col md:flex-row justify-between items-center gap-6 sm:gap-8 text-center sm:text-left">
        <div className="flex items-center gap-3 sm:gap-4 text-[10px] sm:text-xs font-mono uppercase tracking-[0.2em] sm:tracking-[0.3em]">
          <Globe size={14} /> 
          Connected_To://{domain}
        </div>
        <div className="flex gap-6 sm:gap-10 text-[9px] sm:text-[10px] font-bold uppercase tracking-widest">
           <div className="flex items-center gap-2 hover:text-white/50 transition-colors cursor-help"><Zap size={12} className="text-primary"/> Low Latency</div>
           <div className="flex items-center gap-2 hover:text-white/50 transition-colors cursor-help"><Lock size={12} className="text-secondary"/> End-to-End SSL</div>
        </div>
      </footer>
    </div>
  );
};

export default App;
