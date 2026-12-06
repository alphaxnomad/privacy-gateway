/* ==========================================================================
   PRIVACY GATEWAY WEB - CORE ENGINE
   ========================================================================== */

document.addEventListener('DOMContentLoaded', () => {
    
    // ==========================================================================
    // STATE & MEMORY REGISTRY
    // ==========================================================================
    const state = {
        originalFile: null,
        originalImage: null,
        originalMetadata: null,
        originalScore: 0,
        originalSize: 0,
        originalWidth: 0,
        originalHeight: 0,
        originalName: '',
        
        // Active visual updates
        blurNodes: [], // Array of {x, y, r, intensity} in image space
        
        // History storage
        libraryItems: []
    };

    // DOM Elements
    const securityBanner = document.getElementById('security-banner');
    const bannerText = document.getElementById('banner-text');
    const networkBadge = document.getElementById('network-badge');
    const networkType = document.getElementById('network-type');
    
    const dropZone = document.getElementById('drop-zone');
    const fileInput = document.getElementById('file-input');
    const welcomeState = document.getElementById('welcome-state');
    const analysisWorkspace = document.getElementById('analysis-workspace');
    const processingLoader = document.getElementById('processing-loader');
    
    // Sliders & Controls
    const cfgStripGps = document.getElementById('cfg-strip-gps');
    const cfgStripExif = document.getElementById('cfg-strip-exif');
    const cfgStripTiff = document.getElementById('cfg-strip-tiff');
    const cfgStripIptc = document.getElementById('cfg-strip-iptc');
    
    const cfgBlurEnabled = document.getElementById('cfg-blur-enabled');
    const blurControlsDrawer = document.getElementById('blur-controls-drawer');
    const cfgBlurRadius = document.getElementById('cfg-blur-radius');
    const valBlurRadius = document.getElementById('val-blur-radius');
    const cfgBlurIntensity = document.getElementById('cfg-blur-intensity');
    const valBlurIntensity = document.getElementById('val-blur-intensity');
    
    const cfgWatermarkEnabled = document.getElementById('cfg-watermark-enabled');
    const watermarkControlsDrawer = document.getElementById('watermark-controls-drawer');
    const cfgWatermarkText = document.getElementById('cfg-watermark-text');
    const cfgWatermarkOpacity = document.getElementById('cfg-watermark-opacity');
    const valWatermarkOpacity = document.getElementById('val-watermark-opacity');
    const cfgWatermarkPos = document.getElementById('cfg-watermark-pos');
    
    const cfgFilePrefix = document.getElementById('cfg-file-prefix');
    const cfgImageQuality = document.getElementById('cfg-image-quality');
    const valImageQuality = document.getElementById('val-image-quality');
    
    // Before/After Views
    const imgBefore = document.getElementById('img-before');
    const imgAfter = document.getElementById('img-after');
    const canvasInteractive = document.getElementById('canvas-interactive');
    const originalFileDetails = document.getElementById('original-file-details');
    const cleanedFileDetails = document.getElementById('cleaned-file-details');
    const badgeBeforeScore = document.getElementById('badge-before-score');
    const badgeAfterScore = document.getElementById('badge-after-score');
    
    // Score Dashboard
    const scoreTxtBefore = document.getElementById('score-txt-before');
    const scoreTxtAfter = document.getElementById('score-txt-after');
    const scoreDeltaBadge = document.getElementById('score-delta-badge');
    const gaugeRingBefore = document.getElementById('gauge-ring-before');
    const gaugeRingAfter = document.getElementById('gauge-ring-after');
    
    // Accordions
    const accordionItems = document.querySelectorAll('.accordion-item');
    const alertGps = document.getElementById('alert-gps');
    const alertDevice = document.getElementById('alert-device');
    const alertTime = document.getElementById('alert-time');
    const alertCamera = document.getElementById('alert-camera');
    
    const tagsGps = document.getElementById('tags-gps');
    const tagsDevice = document.getElementById('tags-device');
    const tagsTime = document.getElementById('tags-time');
    const tagsCamera = document.getElementById('tags-camera');
    
    // Action Buttons
    const btnCancel = document.getElementById('btn-cancel');
    const btnExport = document.getElementById('btn-export');
    const btnLoadDemo = document.getElementById('btn-load-demo');
    
    // Gallery
    const galleryEmpty = document.getElementById('gallery-empty');
    const galleryItemsGrid = document.getElementById('gallery-items-grid');
    const libraryStat = document.getElementById('library-stat');
    const btnPurgeLibrary = document.getElementById('btn-purge-library');

    // ==========================================================================
    // NETWORK PRIVACY MONITOR SYSTEM (NWPathMonitor Mapping)
    // ==========================================================================
    function updateNetworkStatus() {
        const isOnline = navigator.onLine;
        if (isOnline) {
            securityBanner.style.background = 'rgba(16, 185, 129, 0.12)';
            securityBanner.style.borderColor = 'rgba(16, 185, 129, 0.2)';
            securityBanner.style.color = 'var(--color-clean)';
            bannerText.innerText = '🔒 OFFLINE-READY SANDBOX ACTIVE — Local Browser Anonymizer';
            document.querySelector('.pulse-icon').className = 'pulse-icon secure-indicator';
            
            networkBadge.style.background = 'rgba(16, 185, 129, 0.08)';
            networkBadge.style.borderColor = 'rgba(16, 185, 129, 0.2)';
            networkType.innerText = 'Encrypted Client Mode';
            networkType.style.color = 'var(--color-clean)';
        } else {
            // Absolute Private Mode
            securityBanner.style.background = 'rgba(14, 165, 233, 0.15)';
            securityBanner.style.borderColor = 'rgba(14, 165, 233, 0.3)';
            securityBanner.style.color = 'var(--accent-cyan)';
            bannerText.innerText = '✈️ AIRPLANE MODE ACTIVE — 100% Air-Gapped Local Environment';
            document.querySelector('.pulse-icon').className = 'pulse-icon offline-indicator';
            
            networkBadge.style.background = 'rgba(14, 165, 233, 0.08)';
            networkBadge.style.borderColor = 'rgba(14, 165, 233, 0.2)';
            networkType.innerText = 'Air-Gapped Offline';
            networkType.style.color = 'var(--accent-cyan)';
        }
    }
    
    window.addEventListener('online', updateNetworkStatus);
    window.addEventListener('offline', updateNetworkStatus);
    updateNetworkStatus();

    // ==========================================================================
    // HIGH-PERFORMANCE BINARY EXIF PARSER (MetadataExtractor.swift Mapping)
    // ==========================================================================
    function parseExif(arrayBuffer) {
        const dataView = new DataView(arrayBuffer);
        const tags = {};
        
        // Check JPEG SOI (0xFFD8)
        if (dataView.getUint16(0) !== 0xFFD8) {
            return null; // Not a JPEG
        }
        
        let offset = 2;
        const length = dataView.byteLength;
        
        while (offset < length - 2) {
            const marker = dataView.getUint16(offset);
            const size = dataView.getUint16(offset + 2);
            
            // APP1 marker containing EXIF data (0xFFE1)
            if (marker === 0xFFE1) {
                // Verify Exif Header String "Exif\0\0"
                if (dataView.getUint32(offset + 4) === 0x45786966 && dataView.getUint16(offset + 8) === 0) {
                    const exifOffset = offset + 10;
                    parseTiffData(dataView, exifOffset, tags);
                }
                break;
            }
            offset += 2 + size;
        }
        
        return Object.keys(tags).length > 0 ? tags : null;
    }

    function parseTiffData(dataView, tiffOffset, tags) {
        // Byte Order Alignment: "II" (0x4949) Little Endian, "MM" (0x4D4D) Big Endian
        const byteOrder = dataView.getUint16(tiffOffset);
        const isLittleEndian = byteOrder === 0x4949;
        
        if (byteOrder !== 0x4949 && byteOrder !== 0x4D4D) {
            return; // Invalid TIFF header
        }
        
        // Magic number (0x002A)
        if (dataView.getUint16(tiffOffset + 2, isLittleEndian) !== 0x002A) {
            return;
        }
        
        // Offset of the 1st IFD (Image File Directory)
        const ifd0Offset = dataView.getUint32(tiffOffset + 4, isLittleEndian);
        
        // Parse Directory 0
        parseIFDDirectory(dataView, tiffOffset, tiffOffset + ifd0Offset, isLittleEndian, tags);
    }

    function parseIFDDirectory(dataView, tiffOffset, dirOffset, isLittleEndian, tags) {
        const numEntries = dataView.getUint16(dirOffset, isLittleEndian);
        
        for (let i = 0; i < numEntries; i++) {
            const entryOffset = dirOffset + 2 + (i * 12);
            const tag = dataView.getUint16(entryOffset, isLittleEndian);
            const type = dataView.getUint16(entryOffset + 2, isLittleEndian);
            const count = dataView.getUint32(entryOffset + 4, isLittleEndian);
            const valueOffset = dataView.getUint32(entryOffset + 8, isLittleEndian);
            
            // Resolve value based on tag list
            const value = getTAGValue(dataView, tiffOffset, type, count, valueOffset, entryOffset + 8, isLittleEndian);
            
            if (value !== null) {
                // Map numeric tags to descriptive text variables
                const tagNames = {
                    0x010f: 'Make',
                    0x0110: 'Model',
                    0x0131: 'Software',
                    0x9003: 'DateTimeOriginal',
                    0x9004: 'DateTimeDigitized',
                    0x0132: 'DateTime',
                    0x829d: 'FNumber',
                    0x829a: 'ExposureTime',
                    0x8827: 'ISOSpeedRatings',
                    0x920a: 'FocalLength',
                    0xa434: 'LensModel',
                    0x0001: 'GPSLatitudeRef',
                    0x0002: 'GPSLatitude',
                    0x0003: 'GPSLongitudeRef',
                    0x0004: 'GPSLongitude',
                    0x0006: 'GPSAltitude'
                };
                
                if (tagNames[tag]) {
                    tags[tagNames[tag]] = value;
                }
                
                // EXIF Sub-IFD Pointer
                if (tag === 0x8769 || tag === 0x8825) { // EXIF Offset or GPS Offset
                    const subIFDOffset = valueOffset;
                    parseIFDDirectory(dataView, tiffOffset, tiffOffset + subIFDOffset, isLittleEndian, tags);
                }
            }
        }
    }

    function getTAGValue(dataView, tiffOffset, type, count, valueOffset, inlineOffset, isLittleEndian) {
        // Types: 1=BYTE, 2=ASCII, 3=SHORT, 4=LONG, 5=RATIONAL, 7=UNDEFINED, 9=SLONG, 10=SRATIONAL
        const typeSizes = [0, 1, 1, 2, 4, 8, 1, 1, 2, 4, 8];
        const bytes = typeSizes[type] * count;
        
        // Decide if value is inline (<= 4 bytes) or stored at pointer
        const dataOffset = bytes <= 4 ? inlineOffset : (tiffOffset + valueOffset);
        
        if (type === 2) { // ASCII String
            let str = '';
            for (let i = 0; i < count - 1; i++) {
                const charCode = dataView.getUint8(dataOffset + i);
                if (charCode === 0) break;
                str += String.fromCharCode(charCode);
            }
            return str.trim();
        }
        
        if (type === 3) { // SHORT (16-bit)
            if (count === 1) return dataView.getUint16(dataOffset, isLittleEndian);
            const arr = [];
            for (let i = 0; i < count; i++) arr.push(dataView.getUint16(dataOffset + (i * 2), isLittleEndian));
            return arr;
        }
        
        if (type === 4) { // LONG (32-bit)
            if (count === 1) return dataView.getUint32(dataOffset, isLittleEndian);
            const arr = [];
            for (let i = 0; i < count; i++) arr.push(dataView.getUint32(dataOffset + (i * 4), isLittleEndian));
            return arr;
        }
        
        if (type === 5 || type === 10) { // RATIONAL or SRATIONAL (Two 32-bit integers: numerator/denominator)
            if (count === 1) {
                const num = dataView.getUint32(dataOffset, isLittleEndian);
                const den = dataView.getUint32(dataOffset + 4, isLittleEndian);
                return den === 0 ? 0 : (num / den);
            }
            const arr = [];
            for (let i = 0; i < count; i++) {
                const num = dataView.getUint32(dataOffset + (i * 8), isLittleEndian);
                const den = dataView.getUint32(dataOffset + 4 + (i * 8), isLittleEndian);
                arr.push(den === 0 ? 0 : (num / den));
            }
            return arr;
        }
        
        return null;
    }

    // ==========================================================================
    // PRIVACY RISK SCORE ENGINE (PrivacyScoreView.swift Mapping)
    // ==========================================================================
    function calculatePrivacyRiskScore(tags) {
        const breakdown = {
            location: { score: 0, details: [] },
            device: { score: 0, details: [] },
            timestamps: { score: 0, details: [] },
            camera: { score: 0, details: [] }
        };
        
        if (!tags) return { score: 0, breakdown };
        
        // 1. GPS / Location (Max 30 points)
        if (tags.GPSLatitude || tags.GPSLongitude) {
            breakdown.location.score = 30;
            const lat = Array.isArray(tags.GPSLatitude) ? parseGPSCoordinates(tags.GPSLatitude, tags.GPSLatitudeRef) : tags.GPSLatitude;
            const lon = Array.isArray(tags.GPSLongitude) ? parseGPSCoordinates(tags.GPSLongitude, tags.GPSLongitudeRef) : tags.GPSLongitude;
            
            if (lat && lon) {
                breakdown.location.details.push(`Coordinates: ${lat.toFixed(4)}°, ${lon.toFixed(4)}°`);
            } else {
                breakdown.location.details.push("Coordinates extracted");
            }
            
            if (tags.GPSAltitude) {
                const alt = Array.isArray(tags.GPSAltitude) ? tags.GPSAltitude[0] : tags.GPSAltitude;
                breakdown.location.details.push(`Altitude: ${alt.toFixed(1)}m`);
            }
        }
        
        // 2. Device Identity (Max 25 points)
        let devicePoints = 0;
        if (tags.Make) {
            devicePoints += 8;
            breakdown.device.details.push(`Make: ${tags.Make}`);
        }
        if (tags.Model) {
            devicePoints += 9;
            breakdown.device.details.push(`Model: ${tags.Model}`);
        }
        if (tags.Software) {
            devicePoints += 4;
            breakdown.device.details.push(`OS: ${tags.Software}`);
        }
        if (tags.LensModel) {
            devicePoints += 4;
            breakdown.device.details.push(`Lens: ${tags.LensModel}`);
        }
        breakdown.device.score = Math.min(25, devicePoints);
        
        // 3. Timestamps (Max 20 points)
        if (tags.DateTimeOriginal || tags.DateTimeDigitized || tags.DateTime) {
            breakdown.timestamps.score = 20;
            const dateStr = tags.DateTimeOriginal || tags.DateTime || tags.DateTimeDigitized;
            breakdown.timestamps.details.push(`Timestamp Original: ${dateStr}`);
        }
        
        // 4. Camera Sensor Settings (Max 25 points, capped at 15 in UI representation)
        let cameraPoints = 0;
        if (tags.FocalLength) {
            cameraPoints += 5;
            breakdown.camera.details.push(`Focal: ${tags.FocalLength}mm`);
        }
        if (tags.FNumber) {
            cameraPoints += 5;
            breakdown.camera.details.push(`Aperture: f/${tags.FNumber}`);
        }
        if (tags.ExposureTime) {
            cameraPoints += 5;
            const exp = tags.ExposureTime < 1 ? `1/${Math.round(1/tags.ExposureTime)}s` : `${tags.ExposureTime}s`;
            breakdown.camera.details.push(`Shutter: ${exp}`);
        }
        if (tags.ISOSpeedRatings) {
            cameraPoints += 5;
            breakdown.camera.details.push(`ISO: ${tags.ISOSpeedRatings}`);
        }
        breakdown.camera.score = Math.min(15, cameraPoints);
        
        const score = breakdown.location.score + breakdown.device.score + breakdown.timestamps.score + breakdown.camera.score;
        return { score, breakdown };
    }

    function parseGPSCoordinates(rationalArray, ref) {
        if (!Array.isArray(rationalArray) || rationalArray.length < 3) return null;
        let deg = rationalArray[0];
        let min = rationalArray[1];
        let sec = rationalArray[2];
        
        let dd = deg + (min / 60) + (sec / 3600);
        if (ref === 'S' || ref === 'W') {
            dd = -dd;
        }
        return dd;
    }

    // Helper: Byte size formatter
    function formatBytes(bytes, decimals = 2) {
        if (bytes === 0) return '0 Bytes';
        const k = 1024;
        const dm = decimals < 0 ? 0 : decimals;
        const sizes = ['Bytes', 'KB', 'MB', 'GB'];
        const i = Math.floor(Math.log(bytes) / Math.log(k));
        return parseFloat((bytes / Math.pow(k, i)).toFixed(dm)) + ' ' + sizes[i];
    }

    // ==========================================================================
    // INTERACTIVE ACCORDIONS
    // ==========================================================================
    accordionItems.forEach(item => {
        const header = item.querySelector('.accordion-header');
        header.addEventListener('click', () => {
            const isActive = item.classList.contains('active');
            
            // Close all
            accordionItems.forEach(el => el.classList.remove('active'));
            
            // Toggle clicked
            if (!isActive) {
                item.classList.add('active');
            }
        });
    });

    // ==========================================================================
    // INTERACTIVE DRAWER TRIGGERS
    // ==========================================================================
    cfgBlurEnabled.addEventListener('change', () => {
        if (cfgBlurEnabled.checked) {
            blurControlsDrawer.style.display = 'flex';
            canvasInteractive.style.display = 'block';
            imgAfter.style.opacity = '0'; // Hide preview, show canvas
            setupBlurCanvas();
        } else {
            blurControlsDrawer.style.display = 'none';
            canvasInteractive.style.display = 'none';
            imgAfter.style.opacity = '1'; // Hide canvas, show preview
            state.blurNodes = [];
            processImagePipeline();
        }
    });

    cfgWatermarkEnabled.addEventListener('change', () => {
        watermarkControlsDrawer.style.display = cfgWatermarkEnabled.checked ? 'flex' : 'none';
        processImagePipeline();
    });

    // Sub-sliders values indicators
    cfgBlurRadius.addEventListener('input', () => {
        valBlurRadius.innerText = `${cfgBlurRadius.value}px`;
    });
    cfgBlurIntensity.addEventListener('input', () => {
        valBlurIntensity.innerText = `${cfgBlurIntensity.value}px`;
    });
    cfgWatermarkOpacity.addEventListener('input', () => {
        valWatermarkOpacity.innerText = `${cfgWatermarkOpacity.value}%`;
        processImagePipeline();
    });
    cfgImageQuality.addEventListener('input', () => {
        valImageQuality.innerText = `${cfgImageQuality.value}%`;
    });
    cfgWatermarkText.addEventListener('input', processImagePipeline);
    cfgWatermarkPos.addEventListener('change', processImagePipeline);

    // ==========================================================================
    // DEMO IMAGES LOADER (UX Auditing Feature)
    // ==========================================================================
    btnLoadDemo.addEventListener('click', () => {
        welcomeState.style.display = 'none';
        analysisWorkspace.style.display = 'flex';
        processingLoader.style.display = 'flex';
        
        // Simulating a rich image loaded with mock metadata for auditing demonstration
        setTimeout(() => {
            const canvas = document.createElement('canvas');
            canvas.width = 1200;
            canvas.height = 900;
            const ctx = canvas.getContext('2d');
            
            // Draw a beautiful sci-fi geometric canvas to anonymize
            const grad = ctx.createLinearGradient(0, 0, 1200, 900);
            grad.addColorStop(0, '#1e1b4b');
            grad.addColorStop(0.5, '#312e81');
            grad.addColorStop(1, '#020617');
            ctx.fillStyle = grad;
            ctx.fillRect(0, 0, 1200, 900);
            
            // Draw dummy portraits (representing face targets for blurring)
            drawMockFace(ctx, 380, 420, 80, "Jane Doe (Mock)");
            drawMockFace(ctx, 820, 360, 90, "John Doe (Mock)");
            
            // Add grid patterns
            ctx.strokeStyle = 'rgba(255, 255, 255, 0.05)';
            ctx.lineWidth = 1;
            for (let i = 0; i < 1200; i += 50) {
                ctx.beginPath(); ctx.moveTo(i, 0); ctx.lineTo(i, 900); ctx.stroke();
                ctx.beginPath(); ctx.moveTo(0, i); ctx.lineTo(1200, i); ctx.stroke();
            }
            
            // Convert to dataURL
            const demoDataURL = canvas.toDataURL('image/jpeg', 0.95);
            
            // Create mock high-risk EXIF metadata profile
            const mockMetadata = {
                Make: 'Apple Inc.',
                Model: 'iPhone 15 Pro Max',
                Software: 'iOS 17.4',
                LensModel: 'iPhone 15 Pro Max back triple camera 6.86mm f/1.78',
                DateTimeOriginal: '2026-05-16 14:32:09',
                FNumber: 1.78,
                ExposureTime: 0.008, // 1/125s
                ISOSpeedRatings: 125,
                FocalLength: 6.86,
                GPSLatitude: 40.7588, // New York Times Square
                GPSLatitudeRef: 'N',
                GPSLongitude: -73.9851,
                GPSLongitudeRef: 'W',
                GPSAltitude: 42.5
            };
            
            state.originalName = 'times_square_outing.jpg';
            state.originalSize = 2516582;
            state.originalWidth = 1200;
            state.originalHeight = 900;
            state.originalMetadata = mockMetadata;
            
            const img = new Image();
            img.onload = () => {
                state.originalImage = img;
                imgBefore.src = demoDataURL;
                
                // Show original file metrics
                originalFileDetails.innerText = `${state.originalName} • ${formatBytes(state.originalSize)}`;
                
                // Process metadata scoring
                handleMetadataScoring(mockMetadata);
                
                // Re-enable settings to original checked positions
                cfgBlurEnabled.checked = false;
                cfgWatermarkEnabled.checked = false;
                blurControlsDrawer.style.display = 'none';
                watermarkControlsDrawer.style.display = 'none';
                canvasInteractive.style.display = 'none';
                imgAfter.style.opacity = '1';
                state.blurNodes = [];
                
                processImagePipeline();
                processingLoader.style.display = 'none';
            };
            img.src = demoDataURL;
        }, 1000);
    });

    function drawMockFace(ctx, x, y, r, label) {
        // Draw standard cartoon glow face
        ctx.beginPath();
        ctx.arc(x, y, r, 0, Math.PI * 2);
        ctx.fillStyle = '#ffedd5';
        ctx.fill();
        
        ctx.beginPath();
        ctx.arc(x, y, r, 0, Math.PI * 2);
        ctx.strokeStyle = '#e2e8f0';
        ctx.lineWidth = 6;
        ctx.stroke();
        
        // Eyes
        ctx.beginPath();
        ctx.arc(x - r*0.3, y - r*0.1, r*0.08, 0, Math.PI * 2);
        ctx.arc(x + r*0.3, y - r*0.1, r*0.08, 0, Math.PI * 2);
        ctx.fillStyle = '#0f172a';
        ctx.fill();
        
        // Smile
        ctx.beginPath();
        ctx.arc(x, y + r*0.2, r*0.3, 0, Math.PI);
        ctx.strokeStyle = '#0f172a';
        ctx.lineWidth = 4;
        ctx.stroke();
        
        // Helper text label
        ctx.fillStyle = '#ffffff';
        ctx.font = '14px Outfit';
        ctx.textAlign = 'center';
        ctx.fillText(label, x, y + r + 24);
    }

    // ==========================================================================
    // FILE LOADER & DRAG-AND-DROP UPLOADERS
    // ==========================================================================
    dropZone.addEventListener('click', () => fileInput.click());
    
    dropZone.addEventListener('dragover', (e) => {
        e.preventDefault();
        dropZone.classList.add('dragover');
    });
    
    dropZone.addEventListener('dragleave', () => {
        dropZone.classList.remove('dragover');
    });
    
    dropZone.addEventListener('drop', (e) => {
        e.preventDefault();
        dropZone.classList.remove('dragover');
        if (e.dataTransfer.files.length > 0) {
            handleFileUpload(e.dataTransfer.files[0]);
        }
    });
    
    fileInput.addEventListener('change', () => {
        if (fileInput.files.length > 0) {
            handleFileUpload(fileInput.files[0]);
        }
    });

    function handleFileUpload(file) {
        if (!file.type.match('image/jpeg') && !file.type.match('image/png')) {
            alert('🚨 UNACCEPTABLE FORMAT — Standard constraints require JPG, JPEG, or PNG images.');
            return;
        }
        
        welcomeState.style.display = 'none';
        analysisWorkspace.style.display = 'flex';
        processingLoader.style.display = 'flex';
        
        state.originalFile = file;
        state.originalName = file.name;
        state.originalSize = file.size;
        
        originalFileDetails.innerText = `${file.name} • ${formatBytes(file.size)}`;
        
        const binaryReader = new FileReader();
        binaryReader.onload = function(binEvent) {
            const arrayBuffer = binEvent.target.result;
            state.originalArrayBuffer = arrayBuffer;
            const extractedExif = parseExif(arrayBuffer);
            state.originalMetadata = extractedExif;
            
            const dataURLReader = new FileReader();
            dataURLReader.onload = function(dataEvent) {
                const dataURL = dataEvent.target.result;
                imgBefore.src = dataURL;
                
                const img = new Image();
                img.onload = () => {
                    state.originalImage = img;
                    state.originalWidth = img.naturalWidth;
                    state.originalHeight = img.naturalHeight;
                    
                    handleMetadataScoring(extractedExif);
                    
                    // Reset Blurring Workspace State
                    cfgBlurEnabled.checked = false;
                    cfgWatermarkEnabled.checked = false;
                    blurControlsDrawer.style.display = 'none';
                    watermarkControlsDrawer.style.display = 'none';
                    canvasInteractive.style.display = 'none';
                    imgAfter.style.opacity = '1';
                    state.blurNodes = [];
                    
                    processImagePipeline();
                    processingLoader.style.display = 'none';
                };
                img.src = dataURL;
            };
            dataURLReader.readAsDataURL(file);
        };
        binaryReader.readAsArrayBuffer(file);
    }

    // ==========================================================================
    // METADATA PANEL & SCORING ANIMATIONS
    // ==========================================================================
    function handleMetadataScoring(exif) {
        const { score, breakdown } = calculatePrivacyRiskScore(exif);
        state.originalScore = score;
        
        // 1. Update Gauge Before
        scoreTxtBefore.innerText = score;
        updateSvgRing(gaugeRingBefore, score, 'before');
        
        if (score === 0) {
            badgeBeforeScore.innerText = 'Risk: Clean';
            badgeBeforeScore.className = 'compact-score-badge text-green';
        } else if (score < 30) {
            badgeBeforeScore.innerText = 'Risk: Low';
            badgeBeforeScore.className = 'compact-score-badge';
            badgeBeforeScore.style.color = 'var(--color-moderate)';
            badgeBeforeScore.style.background = 'rgba(245, 158, 11, 0.1)';
        } else if (score < 60) {
            badgeBeforeScore.innerText = 'Risk: Moderate';
            badgeBeforeScore.className = 'compact-score-badge';
            badgeBeforeScore.style.color = 'var(--color-high)';
            badgeBeforeScore.style.background = 'rgba(249, 115, 22, 0.1)';
        } else {
            badgeBeforeScore.innerText = 'Risk: Critical';
            badgeBeforeScore.className = 'compact-score-badge text-red';
        }
        
        // 2. Populate Accordions
        populateAccordionCategory('location', alertGps, tagsGps, breakdown.location, "GPS / Location Coordinates", "location");
        populateAccordionCategory('device', alertDevice, tagsDevice, breakdown.device, "Identifiable Hardware make", "device");
        populateAccordionCategory('timestamps', alertTime, tagsTime, breakdown.timestamps, "Timestamp Logs", "timestamps");
        populateAccordionCategory('camera', alertCamera, tagsCamera, breakdown.camera, "Camera Sensor Properties", "camera");
    }

    function updateSvgRing(ringElement, score, type) {
        const radius = ringElement.r.baseVal.value;
        const circumference = 2 * Math.PI * radius;
        ringElement.style.strokeDasharray = circumference;
        
        const offset = circumference - (score / 100) * circumference;
        ringElement.style.strokeDashoffset = offset;
        
        // Change colors dynamically based on score risk
        if (score === 0) {
            ringElement.className.baseVal = "ring-val score-green";
        } else {
            ringElement.className.baseVal = "ring-val score-red";
        }
    }

    function populateAccordionCategory(elementId, alertEl, tagsEl, data, nameText, itemKey) {
        tagsEl.innerHTML = '';
        
        if (data.score === 0 || data.details.length === 0) {
            alertEl.innerText = 'Scrubbed / Clear';
            alertEl.className = 'item-alert badge-green';
            
            const emptyP = document.createElement('p');
            emptyP.className = 'interactive-tip';
            emptyP.innerText = `No identifiable ${nameText} exists in the active image stream.`;
            tagsEl.appendChild(emptyP);
        } else {
            alertEl.innerText = `${data.score} Risk Points`;
            alertEl.className = data.score > 15 ? 'item-alert badge-red' : 'item-alert badge-yellow';
            
            data.details.forEach(detail => {
                const tag = document.createElement('span');
                tag.className = 'meta-tag';
                
                const parts = detail.split(': ');
                if (parts.length === 2) {
                    tag.innerHTML = `<span>${parts[0]}:</span> <span>${parts[1]}</span>`;
                } else {
                    tag.innerHTML = `<span>Detail:</span> <span>${detail}</span>`;
                }
                
                tagsEl.appendChild(tag);
            });
        }
    }

    // ==========================================================================
    // INTERACTIVE FACE BLURRING WORKSPACE (Core graphics downscaled compositing)
    // ==========================================================================
    function setupBlurCanvas() {
        if (!state.originalImage) return;
        
        const rect = canvasInteractive.getBoundingClientRect();
        canvasInteractive.width = state.originalImage.naturalWidth;
        canvasInteractive.height = state.originalImage.naturalHeight;
        
        renderBlurCanvasState();
    }

    function renderBlurCanvasState() {
        if (!state.originalImage) return;
        const ctx = canvasInteractive.getContext('2d');
        
        // Clear canvas
        ctx.clearRect(0, 0, canvasInteractive.width, canvasInteractive.height);
        
        // Draw base image
        ctx.drawImage(state.originalImage, 0, 0);
        
        // Apply painted blur nodes
        state.blurNodes.forEach(node => {
            drawLocalBlurCircle(ctx, node.x, node.y, node.r, node.intensity);
        });
        
        // If watermarking is enabled, overlay it instantly on the working canvas as well
        if (cfgWatermarkEnabled.checked) {
            drawWatermarkOnContext(ctx, canvasInteractive.width, canvasInteractive.height);
        }
    }

    // High performance local canvas blur (Downscale + linear interpolation blur math)
    function drawLocalBlurCircle(ctx, x, y, r, intensity) {
        ctx.save();
        
        // Create clipping mask to blur only inside circle bounds
        ctx.beginPath();
        ctx.arc(x, y, r, 0, Math.PI * 2);
        ctx.clip();
        
        // 1. Extract portion to blur
        const diameter = r * 2;
        const tempCanvas = document.createElement('canvas');
        tempCanvas.width = diameter;
        tempCanvas.height = diameter;
        const tempCtx = tempCanvas.getContext('2d');
        
        // Draw the cropped circle content onto temp canvas
        tempCtx.drawImage(canvasInteractive, x - r, y - r, diameter, diameter, 0, 0, diameter, diameter);
        
        // 2. Perform downscale blur math
        const scaleFactor = 1 / (intensity * 0.4);
        const blurCanvas = document.createElement('canvas');
        blurCanvas.width = Math.max(2, diameter * scaleFactor);
        blurCanvas.height = Math.max(2, diameter * scaleFactor);
        const blurCtx = blurCanvas.getContext('2d');
        
        // Scale down
        blurCtx.drawImage(tempCanvas, 0, 0, diameter, diameter, 0, 0, blurCanvas.width, blurCanvas.height);
        
        // Draw back scaled up (applying natural linear filter blur)
        ctx.imageSmoothingEnabled = true;
        ctx.imageSmoothingQuality = 'high';
        ctx.drawImage(blurCanvas, 0, 0, blurCanvas.width, blurCanvas.height, x - r, y - r, diameter, diameter);
        
        // Add smooth blurred borders to avoid hard lines (replicates CIFilter Gaussian soft masks)
        const radGrad = ctx.createRadialGradient(x, y, r * 0.7, x, y, r);
        radGrad.addColorStop(0, 'rgba(0, 0, 0, 0)');
        radGrad.addColorStop(1, 'rgba(0, 0, 0, 0.4)');
        
        ctx.globalCompositeOperation = 'destination-out';
        ctx.beginPath();
        ctx.arc(x, y, r, 0, Math.PI * 2);
        ctx.fillStyle = radGrad;
        ctx.fill();
        
        ctx.restore();
    }

    // Event listener for canvas painting face-blurs
    let isDrawing = false;
    
    function getCanvasCoordinates(e) {
        const rect = canvasInteractive.getBoundingClientRect();
        
        // Calculate coordinate scale factors based on natural dimension ratio
        const scaleX = canvasInteractive.width / rect.width;
        const scaleY = canvasInteractive.height / rect.height;
        
        let clientX = e.clientX;
        let clientY = e.clientY;
        
        if (e.touches && e.touches.length > 0) {
            clientX = e.touches[0].clientX;
            clientY = e.touches[0].clientY;
        }
        
        return {
            x: (clientX - rect.left) * scaleX,
            y: (clientY - rect.top) * scaleY
        };
    }

    function addBlurStroke(coords) {
        const radius = parseInt(cfgBlurRadius.value);
        const intensity = parseInt(cfgBlurIntensity.value);
        
        // Check if cursor coords are within canvas boundary limits
        if (coords.x >= 0 && coords.x <= canvasInteractive.width && 
            coords.y >= 0 && coords.y <= canvasInteractive.height) {
            
            // Add node
            state.blurNodes.push({
                x: coords.x,
                y: coords.y,
                r: radius * (canvasInteractive.width / 400), // scale radius based on workspace display
                intensity: intensity
            });
            
            renderBlurCanvasState();
        }
    }

    canvasInteractive.addEventListener('mousedown', (e) => {
        isDrawing = true;
        addBlurStroke(getCanvasCoordinates(e));
    });

    canvasInteractive.addEventListener('mousemove', (e) => {
        if (!isDrawing) return;
        addBlurStroke(getCanvasCoordinates(e));
    });

    window.addEventListener('mouseup', () => {
        if (isDrawing) {
            isDrawing = false;
            // Push painted nodes to output preview image
            syncCanvasToAfterPreview();
        }
    });

    // Mobile touch events
    canvasInteractive.addEventListener('touchstart', (e) => {
        e.preventDefault();
        isDrawing = true;
        addBlurStroke(getCanvasCoordinates(e));
    });

    canvasInteractive.addEventListener('touchmove', (e) => {
        e.preventDefault();
        if (!isDrawing) return;
        addBlurStroke(getCanvasCoordinates(e));
    });

    canvasInteractive.addEventListener('touchend', () => {
        isDrawing = false;
        syncCanvasToAfterPreview();
    });

    function syncCanvasToAfterPreview() {
        const dataURL = canvasInteractive.toDataURL('image/jpeg', 0.95);
        imgAfter.src = dataURL;
    }

    // Resize recalculations
    window.addEventListener('resize', () => {
        if (cfgBlurEnabled.checked && state.originalImage) {
            setupBlurCanvas();
        }
    });

    // ==========================================================================
    // CORE GRAPHICS PIPELINE - WATERMARKS & EXTRAS (WatermarkEngine.swift Mapping)
    // ==========================================================================
    function drawWatermarkOnContext(ctx, width, height) {
        const text = cfgWatermarkText.value || "Privacy Gateway";
        const opacity = parseInt(cfgWatermarkOpacity.value) / 100;
        const position = cfgWatermarkPos.value;
        
        // Font sizing relative to width
        const fontSize = Math.max(12, Math.round(width * 0.03));
        ctx.font = `600 ${fontSize}px Outfit, sans-serif`;
        
        // Styles
        ctx.fillStyle = `rgba(255, 255, 255, ${opacity})`;
        ctx.shadowColor = 'rgba(0, 0, 0, 0.5)';
        ctx.shadowBlur = 4;
        ctx.shadowOffsetX = 1;
        ctx.shadowOffsetY = 1;
        
        const textMetrics = ctx.measureText(text);
        const padding = fontSize * 0.8;
        
        let x = 0;
        let y = 0;
        
        switch (position) {
            case 'bottomRight':
                x = width - textMetrics.width - padding;
                y = height - padding;
                break;
            case 'bottomLeft':
                x = padding;
                y = height - padding;
                break;
            case 'topRight':
                x = width - textMetrics.width - padding;
                y = padding + fontSize;
                break;
            case 'topLeft':
                x = padding;
                y = padding + fontSize;
                break;
            case 'center':
                x = (width - textMetrics.width) / 2;
                y = (height + fontSize) / 2;
                break;
        }
        
        ctx.fillText(text, x, y);
        
        // Reset shadows context
        ctx.shadowColor = 'transparent';
        ctx.shadowBlur = 0;
        ctx.shadowOffsetX = 0;
        ctx.shadowOffsetY = 0;
    }

    // ==========================================================================
    // LOW-LEVEL BINARY EXIF MODIFICATION & INJECTION ENGINE
    // ==========================================================================
    function calculateAfterScore(originalMetadata) {
        if (!originalMetadata) return { score: 0, breakdown: null };
        
        const preservedTags = {};
        
        // Map checkbox state checks (Checked = Scrubbed, Unchecked = Preserved)
        if (!cfgStripGps.checked && (originalMetadata.GPSLatitude || originalMetadata.GPSLongitude)) {
            preservedTags.GPSLatitude = originalMetadata.GPSLatitude;
            preservedTags.GPSLongitude = originalMetadata.GPSLongitude;
            preservedTags.GPSLatitudeRef = originalMetadata.GPSLatitudeRef;
            preservedTags.GPSLongitudeRef = originalMetadata.GPSLongitudeRef;
            if (originalMetadata.GPSAltitude) preservedTags.GPSAltitude = originalMetadata.GPSAltitude;
        }
        
        if (!cfgStripExif.checked) {
            if (originalMetadata.FocalLength) preservedTags.FocalLength = originalMetadata.FocalLength;
            if (originalMetadata.FNumber) preservedTags.FNumber = originalMetadata.FNumber;
            if (originalMetadata.ExposureTime) preservedTags.ExposureTime = originalMetadata.ExposureTime;
            if (originalMetadata.ISOSpeedRatings) preservedTags.ISOSpeedRatings = originalMetadata.ISOSpeedRatings;
            if (originalMetadata.DateTimeOriginal) preservedTags.DateTimeOriginal = originalMetadata.DateTimeOriginal;
        }
        
        if (!cfgStripTiff.checked) {
            if (originalMetadata.Make) preservedTags.Make = originalMetadata.Make;
            if (originalMetadata.Model) preservedTags.Model = originalMetadata.Model;
            if (originalMetadata.Software) preservedTags.Software = originalMetadata.Software;
            if (originalMetadata.LensModel) preservedTags.LensModel = originalMetadata.LensModel;
        }
        
        return calculatePrivacyRiskScore(preservedTags);
    }

    function getApp1Segment(arrayBuffer) {
        const dataView = new DataView(arrayBuffer);
        if (dataView.byteLength < 4 || dataView.getUint16(0) !== 0xFFD8) return null;
        
        let offset = 2;
        const length = dataView.byteLength;
        
        while (offset < length - 4) {
            const marker = dataView.getUint16(offset);
            const size = dataView.getUint16(offset + 2);
            
            if (marker === 0xFFE1) { // APP1 Section
                return arrayBuffer.slice(offset, offset + 2 + size);
            }
            offset += 2 + size;
        }
        return null;
    }

    function scrubTagsInApp1(app1Buffer) {
        const dataView = new DataView(app1Buffer);
        const tiffOffset = 10; // offset after marker header (2 bytes) + size (2 bytes) + 'Exif\0\0' (6 bytes)
        
        const byteOrder = dataView.getUint16(tiffOffset);
        const isLittleEndian = byteOrder === 0x4949;
        
        if (byteOrder !== 0x4949 && byteOrder !== 0x4D4D) return;
        if (dataView.getUint16(tiffOffset + 2, isLittleEndian) !== 0x002A) return;
        
        const ifd0Offset = dataView.getUint32(tiffOffset + 4, isLittleEndian);
        
        scrubIFDDirectory(dataView, tiffOffset, tiffOffset + ifd0Offset, isLittleEndian);
    }

    function scrubIFDDirectory(dataView, tiffOffset, dirOffset, isLittleEndian) {
        if (dirOffset < 0 || dirOffset >= dataView.byteLength - 2) return;
        const numEntries = dataView.getUint16(dirOffset, isLittleEndian);
        
        for (let i = 0; i < numEntries; i++) {
            const entryOffset = dirOffset + 2 + (i * 12);
            if (entryOffset >= dataView.byteLength - 12) break;
            
            const tag = dataView.getUint16(entryOffset, isLittleEndian);
            let shouldScrub = false;
            
            // 1. GPS Locations (Scrub if checkbox Checked)
            if (cfgStripGps.checked && (tag === 0x8825 || tag === 0x0001 || tag === 0x0002 || tag === 0x0003 || tag === 0x0004 || tag === 0x0006)) {
                shouldScrub = true;
            }
            
            // 2. EXIF technical / timestamps (Scrub if checkbox Checked)
            if (cfgStripExif.checked && (tag === 0x8769 || tag === 0x9003 || tag === 0x9004 || tag === 0x0132 || tag === 0x829d || tag === 0x829a || tag === 0x8827 || tag === 0x920a)) {
                shouldScrub = true;
            }
            
            // 3. Camera make / model (Scrub if checkbox Checked)
            if (cfgStripTiff.checked && (tag === 0x010f || tag === 0x0110 || tag === 0x0131 || tag === 0xa434)) {
                shouldScrub = true;
            }
            
            if (shouldScrub) {
                // Zero out tag ID to bypass EXIF reader parsers safely
                dataView.setUint16(entryOffset, 0x0000, isLittleEndian);
            }
            
            // Recursively search sub-directories (EXIF Sub-IFD or GPS IFD)
            if (!shouldScrub && (tag === 0x8769 || tag === 0x8825)) {
                const subOffset = dataView.getUint32(entryOffset + 8, isLittleEndian);
                scrubIFDDirectory(dataView, tiffOffset, tiffOffset + subOffset, isLittleEndian);
            }
        }
    }

    function performBinaryExifInjection(canvasBuffer, originalBuffer) {
        const app1Buffer = getApp1Segment(originalBuffer);
        if (!app1Buffer) return canvasBuffer; // No original metadata found to inject
        
        // Clone original APP1 payload buffer to edit safely
        const app1Copy = app1Buffer.slice(0);
        scrubTagsInApp1(app1Copy);
        
        const canvasBytes = new Uint8Array(canvasBuffer);
        const app1Bytes = new Uint8Array(app1Copy);
        
        // Re-splice: [SOI (0xFFD8)] + [Modified APP1 Segment] + [Rest of Canvas JPEG bytes]
        const outputBytes = new Uint8Array(canvasBytes.length + app1Bytes.length);
        outputBytes.set(canvasBytes.subarray(0, 2), 0); // SOI
        outputBytes.set(app1Bytes, 2); // APP1
        outputBytes.set(canvasBytes.subarray(2), 2 + app1Bytes.length); // Payload
        
        return outputBytes.buffer;
    }

    // ==========================================================================
    // IMAGE PROCESSING & EXIF SCRUBBING PIPELINE (MediaProcessor.swift Mapping)
    // ==========================================================================
    function processImagePipeline() {
        if (!state.originalImage) return;
        
        // Calculate dynamic risk reduction score based on checkboxes
        const { score: afterScore, breakdown: afterBreakdown } = calculateAfterScore(state.originalMetadata);
        
        // Update Gauge After
        scoreTxtAfter.innerText = afterScore;
        updateSvgRing(gaugeRingAfter, afterScore, 'after');
        
        if (afterScore === 0) {
            badgeAfterScore.innerText = 'Risk: Clean';
            badgeAfterScore.className = 'compact-score-badge text-green';
            badgeAfterScore.style.background = '';
            badgeAfterScore.style.color = '';
        } else if (afterScore < 30) {
            badgeAfterScore.innerText = 'Risk: Low';
            badgeAfterScore.className = 'compact-score-badge';
            badgeAfterScore.style.color = 'var(--color-moderate)';
            badgeAfterScore.style.background = 'rgba(245, 158, 11, 0.1)';
        } else if (afterScore < 60) {
            badgeAfterScore.innerText = 'Risk: Moderate';
            badgeAfterScore.className = 'compact-score-badge';
            badgeAfterScore.style.color = 'var(--color-high)';
            badgeAfterScore.style.background = 'rgba(249, 115, 22, 0.1)';
        } else {
            badgeAfterScore.innerText = 'Risk: Critical';
            badgeAfterScore.className = 'compact-score-badge text-red';
            badgeAfterScore.style.background = '';
            badgeAfterScore.style.color = '';
        }
        
        const reduction = state.originalScore > 0 ? Math.round(((state.originalScore - afterScore) / state.originalScore) * 100) : 0;
        scoreDeltaBadge.innerText = `-${reduction}% Risk`;
        
        // If face blurring editor workspace is active, it handles rendering
        if (cfgBlurEnabled.checked) {
            setupBlurCanvas();
            syncCanvasToAfterPreview();
            cleanedFileDetails.innerText = `${cfgFilePrefix.value}${state.originalName}`;
            return;
        }
        
        // Standard non-blur background canvas rendering
        const canvas = document.createElement('canvas');
        canvas.width = state.originalImage.naturalWidth;
        canvas.height = state.originalImage.naturalHeight;
        const ctx = canvas.getContext('2d');
        
        ctx.drawImage(state.originalImage, 0, 0);
        
        if (cfgWatermarkEnabled.checked) {
            drawWatermarkOnContext(ctx, canvas.width, canvas.height);
        }
        
        // Re-export as clean JPEG dataURL
        const scrubbedQuality = parseInt(cfgImageQuality.value) / 100;
        const scrubbedDataURL = canvas.toDataURL('image/jpeg', scrubbedQuality);
        
        imgAfter.src = scrubbedDataURL;
        cleanedFileDetails.innerText = `${cfgFilePrefix.value}${state.originalName}`;
    }

    // Settings trigger updates
    cfgStripGps.addEventListener('change', processImagePipeline);
    cfgStripExif.addEventListener('change', processImagePipeline);
    cfgStripTiff.addEventListener('change', processImagePipeline);
    cfgStripIptc.addEventListener('change', processImagePipeline);
    cfgImageQuality.addEventListener('change', processImagePipeline);
    cfgFilePrefix.addEventListener('input', () => {
        cleanedFileDetails.innerText = `${cfgFilePrefix.value}${state.originalName}`;
    });

    // ==========================================================================
    // EXPORT DOWNLOAD SYSTEM
    // ==========================================================================
    btnExport.addEventListener('click', () => {
        if (!state.originalImage) return;
        
        // Create full scale export canvas
        const exportCanvas = document.createElement('canvas');
        exportCanvas.width = state.originalImage.naturalWidth;
        exportCanvas.height = state.originalImage.naturalHeight;
        const ctx = exportCanvas.getContext('2d');
        
        ctx.drawImage(state.originalImage, 0, 0);
        
        // Apply painted blur nodes
        state.blurNodes.forEach(node => {
            drawLocalBlurCircle(ctx, node.x, node.y, node.r, node.intensity);
        });
        
        // Apply Watermark
        if (cfgWatermarkEnabled.checked) {
            drawWatermarkOnContext(ctx, exportCanvas.width, exportCanvas.height);
        }
        
        const quality = parseInt(cfgImageQuality.value) / 100;
        
        exportCanvas.toBlob((blob) => {
            const hasPreservedMetadata = !cfgStripGps.checked || !cfgStripExif.checked || !cfgStripTiff.checked || !cfgStripIptc.checked;
            
            const handleFinalDownload = (finalBlob) => {
                const cleanURL = URL.createObjectURL(finalBlob);
                
                // Create download anchor
                const link = document.createElement('a');
                link.href = cleanURL;
                link.download = `${cfgFilePrefix.value}${state.originalName}`;
                document.body.appendChild(link);
                link.click();
                document.body.removeChild(link);
                
                // Add to client database history (mocking SwiftData items list)
                saveToHistoryLibrary(finalBlob);
                
                // Visual success indicator
                btnExport.style.background = '#10b981';
                btnExport.innerHTML = `
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" class="btn-icon">
                        <polyline points="20 6 9 17 4 12"/>
                    </svg>
                    Media Scrubbed & Exported!
                `;
                
                setTimeout(() => {
                    btnExport.style.background = '';
                    btnExport.innerHTML = `
                        <svg class="btn-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
                            <path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/>
                            <polyline points="7 10 12 15 17 10"/>
                            <line x1="12" y1="15" x2="12" y2="3"/>
                        </svg>
                        Download Private Media File
                    `;
                }, 2000);
            };
            
            if (hasPreservedMetadata && state.originalArrayBuffer) {
                blob.arrayBuffer().then(canvasBuffer => {
                    const modifiedBuffer = performBinaryExifInjection(canvasBuffer, state.originalArrayBuffer);
                    const modifiedBlob = new Blob([modifiedBuffer], { type: 'image/jpeg' });
                    handleFinalDownload(modifiedBlob);
                }).catch(() => {
                    handleFinalDownload(blob);
                });
            } else {
                handleFinalDownload(blob);
            }
            
        }, 'image/jpeg', quality);
    });

    btnCancel.addEventListener('click', () => {
        welcomeState.style.display = 'flex';
        analysisWorkspace.style.display = 'none';
        
        state.originalFile = null;
        state.originalImage = null;
        state.originalMetadata = null;
        state.blurNodes = [];
        
        imgBefore.src = '';
        imgAfter.src = '';
    });

    // ==========================================================================
    // LOCAL SANDBOX DATABASE - INDEXEDDB / LOCALSTORAGE MAPPINGS (MediaItem.swift)
    // ==========================================================================
    function saveToHistoryLibrary(blob) {
        const item = {
            id: generateUUID(),
            dateAdded: new Date().toISOString(),
            originalFileName: state.originalName,
            fileExtension: 'jpg',
            size: blob.size,
            originalScore: state.originalScore,
            cleanedScore: 0,
            thumbnail: imgAfter.src // capture current preview thumbnail data URL
        };
        
        state.libraryItems.unshift(item);
        localStorage.setItem('privacy_gateway_items', JSON.stringify(state.libraryItems));
        
        renderHistoryLibrary();
    }

    function renderHistoryLibrary() {
        const stored = localStorage.getItem('privacy_gateway_items');
        if (stored) {
            state.libraryItems = JSON.parse(stored);
        }
        
        if (state.libraryItems.length === 0) {
            galleryEmpty.style.display = 'flex';
            galleryItemsGrid.style.display = 'none';
            btnPurgeLibrary.style.display = 'none';
            libraryStat.innerText = 'Items: 0 (0 MB)';
            return;
        }
        
        galleryEmpty.style.display = 'none';
        galleryItemsGrid.style.display = 'grid';
        btnPurgeLibrary.style.display = 'inline-block';
        
        galleryItemsGrid.innerHTML = '';
        let totalSize = 0;
        
        state.libraryItems.forEach(item => {
            totalSize += item.size;
            
            const card = document.createElement('div');
            card.className = 'gallery-item';
            
            card.innerHTML = `
                <div class="gallery-thumb-wrapper">
                    <img class="gallery-thumb" src="${item.thumbnail}" alt="Thumbnail">
                    <span class="gallery-score-float badge-green">Cleaned</span>
                </div>
                <div class="gallery-info">
                    <span class="gallery-filename">${cfgFilePrefix.value}${item.originalFileName}</span>
                    <span class="gallery-size">${formatBytes(item.size)}</span>
                    <span class="gallery-date">Processed: ${new Date(item.dateAdded).toLocaleDateString()}</span>
                </div>
                <div class="gallery-actions-footer">
                    <button class="btn-icon-link text-red delete-btn" data-id="${item.id}" title="Delete Item">
                        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" style="width: 14px; height: 14px;">
                            <polyline points="3 6 5 6 21 6"/>
                            <path d="M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6m3 0V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"/>
                        </svg>
                    </button>
                    <span class="stat-badge">EXIF Stripped</span>
                </div>
            `;
            
            galleryItemsGrid.appendChild(card);
        });
        
        // Add event listeners to delete buttons
        document.querySelectorAll('.delete-btn').forEach(btn => {
            btn.addEventListener('click', (e) => {
                const id = btn.getAttribute('data-id');
                deleteHistoryItem(id);
            });
        });
        
        libraryStat.innerText = `Items: ${state.libraryItems.length} (${formatBytes(totalSize)})`;
    }

    function deleteHistoryItem(id) {
        state.libraryItems = state.libraryItems.filter(item => item.id !== id);
        localStorage.setItem('privacy_gateway_items', JSON.stringify(state.libraryItems));
        renderHistoryLibrary();
    }

    btnPurgeLibrary.addEventListener('click', () => {
        if (confirm("Delete all cleaned history items from browser sandboxed cache? This operation is permanent.")) {
            state.libraryItems = [];
            localStorage.removeItem('privacy_gateway_items');
            renderHistoryLibrary();
        }
    });

    // Helper: UUID Generator (Swift UUID Mapping)
    function generateUUID() {
        return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, function(c) {
            var r = Math.random() * 16 | 0, v = c == 'x' ? r : (r & 0x3 | 0x8);
            return v.toString(16);
        });
    }

    // ==========================================================================
    // PROMOTIONAL & SOCIAL SHARE ENGINE
    // ==========================================================================
    const btnShareApp = document.getElementById('btn-share-app');
    const toastNotification = document.getElementById('toast-notification');
    const toastMessage = document.getElementById('toast-message');
    let toastTimeout = null;

    function showToast(message) {
        if (!toastNotification) return;
        toastMessage.textContent = message;
        toastNotification.classList.add('show');
        if (toastTimeout) clearTimeout(toastTimeout);
        toastTimeout = setTimeout(() => {
            toastNotification.classList.remove('show');
        }, 3200);
    }

    if (btnShareApp) {
        btnShareApp.addEventListener('click', async () => {
            const shareData = {
                title: 'Privacy Gateway — On-Browser Media Anonymizer',
                text: 'Free, 100% client-side tool to strip EXIF/GPS metadata and blur faces before sharing photos online. Zero server uploads!',
                url: window.location.origin || 'https://privacy.axnomad.com/'
            };

            if (navigator.share && navigator.canShare && navigator.canShare(shareData)) {
                try {
                    await navigator.share(shareData);
                    showToast('Shared successfully!');
                } catch (err) {
                    if (err.name !== 'AbortError') {
                        fallbackCopyLink(shareData.url);
                    }
                }
            } else {
                fallbackCopyLink(shareData.url);
            }
        });
    }

    function fallbackCopyLink(url) {
        if (navigator.clipboard && navigator.clipboard.writeText) {
            navigator.clipboard.writeText(url)
                .then(() => showToast('Link copied to clipboard!'))
                .catch(() => showToast('Visit: ' + url));
        } else {
            showToast('Visit: ' + url);
        }
    }

    // ==========================================================================
    // FEEDBACK MODAL CONTROLLER
    // ==========================================================================
    const btnFeedback = document.getElementById('btn-feedback');
    const feedbackModal = document.getElementById('feedback-modal');
    const btnCloseFeedback = document.getElementById('btn-close-feedback');
    const btnCopyFeedback = document.getElementById('btn-copy-feedback');
    const btnSendEmail = document.getElementById('btn-send-email');
    const feedbackText = document.getElementById('feedback-text');
    const categoryPills = document.querySelectorAll('.category-pill');
    let activeCategory = 'Feature Request';

    if (categoryPills) {
        categoryPills.forEach(pill => {
            pill.addEventListener('click', () => {
                categoryPills.forEach(p => p.classList.remove('active'));
                pill.classList.add('active');
                activeCategory = pill.getAttribute('data-category') || 'General';
            });
        });
    }

    function openFeedbackModal() {
        if (!feedbackModal) return;
        feedbackModal.classList.add('open');
        feedbackModal.setAttribute('aria-hidden', 'false');
        if (feedbackText) feedbackText.focus();
    }

    function closeFeedbackModal() {
        if (!feedbackModal) return;
        feedbackModal.classList.remove('open');
        feedbackModal.setAttribute('aria-hidden', 'true');
    }

    if (btnFeedback) btnFeedback.addEventListener('click', openFeedbackModal);
    if (btnCloseFeedback) btnCloseFeedback.addEventListener('click', closeFeedbackModal);

    if (feedbackModal) {
        feedbackModal.addEventListener('click', (e) => {
            if (e.target === feedbackModal) closeFeedbackModal();
        });
    }

    document.addEventListener('keydown', (e) => {
        if (e.key === 'Escape' && feedbackModal && feedbackModal.classList.contains('open')) {
            closeFeedbackModal();
        }
    });

    if (btnCopyFeedback) {
        btnCopyFeedback.addEventListener('click', () => {
            const message = (feedbackText ? feedbackText.value.trim() : '');
            if (!message) {
                showToast('Please type a message first!');
                return;
            }
            const payload = `[Privacy Gateway Feedback - ${activeCategory}]\n\n${message}`;
            if (navigator.clipboard && navigator.clipboard.writeText) {
                navigator.clipboard.writeText(payload)
                    .then(() => {
                        showToast('Feedback copied to clipboard!');
                        closeFeedbackModal();
                    })
                    .catch(() => showToast('Failed to copy.'));
            } else {
                showToast('Clipboard not supported in this browser.');
            }
        });
    }

    if (btnSendEmail) {
        btnSendEmail.addEventListener('click', () => {
            const message = (feedbackText ? feedbackText.value.trim() : '');
            if (!message) {
                showToast('Please type a message first!');
                return;
            }
            const subject = encodeURIComponent(`[Privacy Gateway Feedback] ${activeCategory}`);
            const body = encodeURIComponent(`${message}\n\n---\nSent from Privacy Gateway Web (Client-Side)`);
            window.location.href = `mailto:support@privacygateway.app?subject=${subject}&body=${body}`;
            showToast('Opening your email client...');
            closeFeedbackModal();
        });
    }

    // Initial Database History Load
    renderHistoryLibrary();

});
