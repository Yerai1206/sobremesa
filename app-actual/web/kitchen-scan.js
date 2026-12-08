// Decode the selected photograph locally. Load the reader only when needed.
const kitchenReaders = new Map();
function loadKitchenReader(url) {
  if (!kitchenReaders.has(url)) {
    kitchenReaders.set(url, new Promise((resolve, reject) => {
      const script = document.createElement('script');
      script.src = url;
      script.onload = resolve;
      script.onerror = () => { kitchenReaders.delete(url); reject(Error('Descarga del lector fallida')); };
      document.head.append(script);
    }));
  }
  return kitchenReaders.get(url);
}
window.sobremesaScanImage = (kind, camera) => new Promise((resolve, reject) => {
  const input = document.createElement('input');
  input.type = 'file';
  input.accept = 'image/*';
  if (camera) input.capture = 'environment';
  input.oncancel = () => resolve(null);
  input.onchange = async () => {
    const file = input.files[0];
    if (!file) return resolve(null);
    const url = URL.createObjectURL(file);
    try {
      if (kind === 'barcode') {
        await loadKitchenReader('https://cdn.jsdelivr.net/npm/@zxing/library@0.21.3/umd/index.min.js');
        const result = await new ZXing.BrowserMultiFormatReader().decodeFromImageUrl(url);
        resolve(result.getText());
      } else {
        await loadKitchenReader('https://cdn.jsdelivr.net/npm/tesseract.js@5.1.1/dist/tesseract.min.js');
        const worker = await Tesseract.createWorker('spa');
        try { resolve((await worker.recognize(file)).data.text); }
        finally { await worker.terminate(); }
      }
    } catch (error) { reject(error); }
    finally { URL.revokeObjectURL(url); }
  };
  input.click();
});
