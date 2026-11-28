import crypto from "crypto";
import fs from "fs";
import path from "path";
import { spawnSync } from "child_process";

const MARKER_MAIN = "/*__YOGO75_MAIN_PATCH_V2__*/";
const MARKER_API = "/*__YOGO75_API_PATCH_V2__*/";
const MARKER_UI = "/*__YOGO75_UI_PATCH_V2__*/";
const LEGACY_MARKER = "/*__YOGO75_PATCH_V1__*/";

const DEFAULT_RESOURCES = "C:\\Program Files\\ATK HUB\\resources";

const args = process.argv.slice(2);
const cmd = args.find((a) => !a.startsWith("-")) || "status";
const dryRunOut = args.find((a) => a.startsWith("--dry-run-dir="))?.split("=")[1] || null;
const customResources = args.find((a) => a.startsWith("--resources-dir="))?.split("=")[1] || DEFAULT_RESOURCES;
const langArg = args.find((a) => a.startsWith("--lang="))?.split("=")[1]?.toLowerCase() || "auto";
const pauseOnExit = args.includes("--pause");

function detectLang() {
  if (langArg === "ru" || langArg === "en") return langArg;
  try {
    const loc = Intl.DateTimeFormat().resolvedOptions().locale || process.env.LANG || "";
    if (loc.toLowerCase().startsWith("ru")) return "ru";
  } catch {}
  return "en";
}

const LANG = detectLang();

const MSG = {
  en: {
    statusHeader: "=== ATK HUB Patch Status ===",
    notFound: "NOT FOUND",
    patched: "PATCHED",
    original: "ORIGINAL",
    backupLabel: "backup (.orig.bak)",
    yes: "YES",
    no: "no",
    fileNotFound: (p) => `File not found: ${p}`,
    missingFragment: (label) =>
      `Target code fragment not found for [${label}] (unsupported or heavily modified ATK HUB version)`,
    missingMainJs: "dist-electron/main/index.js not found inside app.asar",
    missingEvision: "EvisionV2 controller chunk (dsSleepH:0) not found in main/app.asar",
    missingPerf: 'PerformancePower component (id:"performance-setting-sleep-time") not found in main/app.asar',
    missingLedHooks: (n) => `Could not locate EvisionV2 LED setter methods (matched ${n})`,
    checkingSyntax: (rel) => `Verifying patched JS syntax: ${rel} ...`,
    syntaxError: (label, err) => `Syntax check failed after patching [${label}]:\n${err}`,
    dryRunOk: (dir) => `[DRY-RUN OK] All syntax checks passed; test archives written to ${dir}`,
    savingBackup: (bak) => `Saving clean backup of original archive: ${bak}`,
    repackingApp: "Repacking resources/app.asar ...",
    repackingMain: "Repacking resources/main/app.asar ...",
    applyOk: "[OK] ATK HUB patch applied successfully!",
    restoringBackup: (bak, dst) => `Restoring original archive ${bak} -> ${dst}`,
    backupMissingSkip: (dst) => `[i] No backup (.orig.bak) found for ${dst} (skipping)`,
    rollbackOk: "[OK] Original ATK HUB files restored successfully!",
    unknownCmd: (c) => `Unknown command: ${c} (use: status | apply | rollback | help)`,
    errorPrefix: "[ERROR]",
    helpText: `Usage: node patch-atkhub.mjs [status|apply|rollback] [--lang=en|ru] [--resources-dir=PATH] [--dry-run-dir=PATH]`,
  },
  ru: {
    statusHeader: "=== Статус патча ATK HUB ===",
    notFound: "НЕ НАЙДЕН",
    patched: "ПРОПАТЧЕН",
    original: "ОРИГИНАЛ",
    backupLabel: "резервная копия (.orig.bak)",
    yes: "ЕСТЬ",
    no: "нет",
    fileNotFound: (p) => `Файл не найден: ${p}`,
    missingFragment: (label) =>
      `Не найден целевой фрагмент для патча [${label}] (возможно, сильно изменилась структура ATK HUB)`,
    missingMainJs: "dist-electron/main/index.js не найден в app.asar",
    missingEvision: "Модуль EvisionV2 (dsSleepH:0) не найден в main/app.asar",
    missingPerf: 'Модуль PerformancePower (id:"performance-setting-sleep-time") не найден в main/app.asar',
    missingLedHooks: (n) => `Не найдены методы подсветки EvisionV2 (найдено ${n})`,
    checkingSyntax: (rel) => `Проверка синтаксиса JS после патча: ${rel} ...`,
    syntaxError: (label, err) => `Синтаксическая ошибка после патча [${label}]:\n${err}`,
    dryRunOk: (dir) => `[DRY-RUN OK] Все синтаксические проверки пройдены, тестовые архивы собраны в ${dir}`,
    savingBackup: (bak) => `Сохраняю резервную копию текущего оригинала: ${bak}`,
    repackingApp: "Пересобираю resources/app.asar ...",
    repackingMain: "Пересобираю resources/main/app.asar ...",
    applyOk: "[OK] Патч ATK HUB успешно установлен!",
    restoringBackup: (bak, dst) => `Восстанавливаю оригинал из ${bak} -> ${dst}`,
    backupMissingSkip: (dst) => `[i] Резервная копия (.orig.bak) не найдена для ${dst} (пропуск)`,
    rollbackOk: "[OK] Оригинальные файлы ATK HUB успешно восстановлены!",
    unknownCmd: (c) => `Неизвестная команда: ${c} (используйте: status | apply | rollback | help)`,
    errorPrefix: "[ОШИБКА]",
    helpText: `Использование: node patch-atkhub.mjs [status|apply|rollback] [--lang=en|ru] [--resources-dir=ПУТЬ] [--dry-run-dir=ПУТЬ]`,
  },
}[LANG];

const APP_ASAR = path.join(customResources, "app.asar");
const MAIN_ASAR = path.join(customResources, "main", "app.asar");

function readAsarHeader(asarPath) {
  const fd = fs.openSync(asarPath, "r");
  try {
    const pre = Buffer.alloc(16);
    fs.readSync(fd, pre, 0, 16, 0);
    const headerSize = pre.readUInt32LE(4);
    const jsonSize = pre.readUInt32LE(12);
    const jsonBuf = Buffer.alloc(jsonSize);
    fs.readSync(fd, jsonBuf, 0, jsonSize, 16);
    return {
      header: JSON.parse(jsonBuf.toString("utf8")),
      dataOffset: 8 + headerSize,
    };
  } finally {
    fs.closeSync(fd);
  }
}

function getAsarEntry(header, relPath) {
  const parts = relPath.split("/").filter(Boolean);
  let cur = header;
  for (const p of parts) {
    if (!cur.files || !cur.files[p]) return null;
    cur = cur.files[p];
  }
  return cur;
}

function readFileFromAsar(asarPath, relPath) {
  const { header, dataOffset } = readAsarHeader(asarPath);
  const entry = getAsarEntry(header, relPath);
  if (!entry || entry.offset === undefined) return null;
  const fd = fs.openSync(asarPath, "r");
  try {
    const buf = Buffer.alloc(entry.size);
    fs.readSync(fd, buf, 0, entry.size, dataOffset + Number(entry.offset));
    return buf;
  } finally {
    fs.closeSync(fd);
  }
}

function findStaticChunkContaining(asarPath, header, needle) {
  const staticFiles = Object.keys(header.files?.static?.files || {}).filter((k) => k.endsWith(".js"));
  for (const sf of staticFiles) {
    const rel = `static/${sf}`;
    const buf = readFileFromAsar(asarPath, rel);
    if (!buf) continue;
    const str = buf.toString("utf8");
    if (str.includes(needle)) {
      return { rel, str };
    }
  }
  return null;
}

function calcIntegrity(buf) {
  const blockSize = 4 * 1024 * 1024;
  const hash = crypto.createHash("sha256").update(buf).digest("hex");
  const blocks = [];
  if (buf.length === 0) {
    blocks.push(hash);
  } else {
    for (let i = 0; i < buf.length; i += blockSize) {
      blocks.push(
        crypto
          .createHash("sha256")
          .update(buf.subarray(i, Math.min(i + blockSize, buf.length)))
          .digest("hex")
      );
    }
  }
  return { algorithm: "SHA256", hash, blockSize, blocks };
}

function replaceRegexOnce(src, regex, replacement, label) {
  if (regex.global) {
    throw new Error(`Internal error: regex for [${label}] must not use /g flag`);
  }
  if (!regex.test(src)) {
    throw new Error(MSG.missingFragment(label));
  }
  return src.replace(regex, replacement);
}

function buildMainElectronPatch(code) {
  if (code.includes(MARKER_MAIN)) return code;
  // Disable background dotScreen polling on 2.4G wireless dongle PID 4607 (keep wired PID 4507 intact)
  const re = /!\[4507,4607\]\.includes\(([A-Za-z_$][\w$]*)\.productId\)/g;
  if (!re.test(code)) {
    throw new Error(MSG.missingFragment("dotScreen wireless 4607 exclusion"));
  }
  const out = code.replace(re, "![4507].includes($1.productId)");
  return out + "\n" + MARKER_MAIN;
}

function buildApiPatch(code) {
  if (code.includes(MARKER_API)) return code;

  // 1. Prevent 32->64 byte report size switch on wireless retries in getSendCandidates
  let out = replaceRegexOnce(
    code,
    /return ([A-Za-z_$][\w$]*)\(this\.outputReportSize>=([A-Za-z_$][\w$]*)\?this\.outputReportSize:\2,this\.outputReportId\|\|([A-Za-z_$][\w$]*)\),\1\(\2,this\.outputReportId\|\|\3\),\1\(64,this\.outputReportId\|\|\3\),([A-Za-z_$][\w$]*)/,
    "return $1(this.outputReportSize>=$2?this.outputReportSize:$2,this.outputReportId||$3),$1($2,this.outputReportId||$3),this.isWireless||$1(64,this.outputReportId||$3),$4",
    "wireless report size guard"
  );

  // Scope remaining edits tightly around the EvisionV2 controller class (anchored at dsSleepH:0)
  const evAnchor = out.indexOf("dsSleepH:0,dsSleepL:0,dsSleepM:0");
  if (evAnchor < 0) {
    throw new Error(MSG.missingEvision);
  }
  const sliceStart = Math.max(0, evAnchor - 600);
  const sliceEnd = Math.min(out.length, evAnchor + 80000);
  let ev = out.slice(sliceStart, sliceEnd);

  // 2. Non-zero safe defaults for sleep (300s = 5min) and dsSleep (3600s = 60min)
  ev = replaceRegexOnce(ev, /dsSleepH:0,dsSleepL:0,dsSleepM:0/, "dsSleepH:0,dsSleepL:16,dsSleepM:14", "dsSleep default 3600s");
  ev = replaceRegexOnce(ev, /sleepH:0,sleepL:0,sleepM:0/, "sleepH:0,sleepL:44,sleepM:1", "sleep default 300s");

  // 3. Fix sleepH typo in setLightConfig (wrote high byte to sleepH instead of sleepM), clamp to 16-bit safe range, and preload config before LED writes
  ev = replaceRegexOnce(
    ev,
    /([A-Za-z_$][\w$]*)\.sleep\)\{const ([A-Za-z_$][\w$]*)=\1\.sleep>>8&255;this\.evisionConfig\.sleepL=255&\1\.sleep,this\.evisionConfig\.sleepH=\2\}/,
    "$1.sleep){const _sl=$1.sleep===65535||$1.sleep===16777215?65535:Math.min(64800,$1.sleep);this.evisionConfig.sleepL=255&_sl,this.evisionConfig.sleepM=_sl>>8&255,this.evisionConfig.sleepH=0}",
    "setLightConfig sleepM fix"
  );

  let ledHookCount = 0;
  ev = ev.replace(/async (setLightConfig|setSideLight|setDotLight|setLogoLight)\(([A-Za-z_$][\w$]*)\)\{/g, (_m, fn, arg) => {
    ledHookCount++;
    return `async ${fn}(${arg}){this._cfgLoaded||await(this.isWireless?this.getKeyFunctionWireless():this.getKeyFunction());`;
  });
  if (ledHookCount < 3) {
    throw new Error(MSG.missingLedHooks(ledHookCount));
  }

  // 4. Expose dsSleepTime in getKeyboardFunction
  ev = replaceRegexOnce(
    ev,
    /lowLatencyMode:([A-Za-z_$][\w$]*),sleepTime:([A-Za-z_$][\w$]*)\};return this\.result\(!0,([A-Za-z_$][\w$]*)\)\}/,
    "lowLatencyMode:$1,sleepTime:$2,dsSleepTime:(this.evisionConfig.dsSleepL|this.evisionConfig.dsSleepM<<8|this.evisionConfig.dsSleepH<<16)||3600};return this.result(!0,$3)}",
    "getKeyboardFunction dsSleepTime"
  );

  // 5a. Auto-heal zero dsSleep after wired getKeyFunction read
  ev = replaceRegexOnce(
    ev,
    /for\(const\[([A-Za-z_$][\w$]*),([A-Za-z_$][\w$]*)\]of Object\.entries\(this\.fieldMap\)\)\2<56&&\(this\.evisionConfig\[\1\]=([A-Za-z_$][\w$]*)\.getUint8\(\2\)\);/,
    "$&0===(this.evisionConfig.dsSleepL|this.evisionConfig.dsSleepM|this.evisionConfig.dsSleepH)&&(this.evisionConfig.dsSleepL=16,this.evisionConfig.dsSleepM=14,this.evisionConfig.dsSleepH=0),this._cfgLoaded=!0;",
    "getKeyFunction zero-dsSleep heal"
  );

  // 5b. Fix 27->16 byte overflow in getKeyFunctionWireless (offset 48 + 16 = 64 bytes; 27 exceeded 24-byte wireless payload)
  ev = replaceRegexOnce(
    ev,
    /\.create\(27,2\*this\._maxdataLen\)/,
    ".create(16,2*this._maxdataLen)",
    "getKeyFunctionWireless 27->16 length fix"
  );

  ev = replaceRegexOnce(
    ev,
    /([A-Za-z_$][\w$]*)\.push\(\.\.\.new Uint8Array\(([A-Za-z_$][\w$]*)\.data\.buffer\),\.\.\.new Uint8Array\(([A-Za-z_$][\w$]*)\.data\.buffer\),\.\.\.new Uint8Array\(([A-Za-z_$][\w$]*)\.data\.buffer\)\);for\(const\[([A-Za-z_$][\w$]*),([A-Za-z_$][\w$]*)\]of Object\.entries\(this\.fieldMap\)\)this\.evisionConfig\[\5\]=\1\[\6\];/,
    "if($2.data&&$3.data&&$4.data){$1.push(...new Uint8Array($2.data.buffer,$2.data.byteOffset,24),...new Uint8Array($3.data.buffer,$3.data.byteOffset,24),...new Uint8Array($4.data.buffer,$4.data.byteOffset,16));for(const[_k,_i]of Object.entries(this.fieldMap))_i<64&&(this.evisionConfig[_k]=$1[_i]);0===(this.evisionConfig.dsSleepL|this.evisionConfig.dsSleepM|this.evisionConfig.dsSleepH)&&(this.evisionConfig.dsSleepL=16,this.evisionConfig.dsSleepM=14,this.evisionConfig.dsSleepH=0),this._cfgLoaded=!0}",
    "getKeyFunctionWireless slice & heal"
  );

  // 6. Support dsSleepTime in dealKeyFunction & guard against writing 0 or >16-bit sleep/dsSleep in writeKeyFunction
  ev = replaceRegexOnce(
    ev,
    /const ([A-Za-z_$][\w$]*)=null===\(([A-Za-z_$][\w$]*)=([A-Za-z_$][\w$]*)\.keyboardConfig\)\|\|void 0===\2\?void 0:\2\.sleepTime;this\.evisionConfig\.sleepL=255&\1,this\.evisionConfig\.sleepM=\1>>8&255,this\.evisionConfig\.sleepH=\1>>16&255,this\.evisionConfig\.scanDelay=\3\.keyboardConfig\.lowLatencyMode>=1\?0:2\}async writeKeyFunction\(\)\{await this\.startCorrespond\(\);/,
    "const $1=null===($2=$3.keyboardConfig)||void 0===$2?void 0:$2.sleepTime;if(null!=$1&&$1>0){const _sl=$1===65535||$1===16777215?65535:Math.min(64800,$1);this.evisionConfig.sleepL=255&_sl,this.evisionConfig.sleepM=_sl>>8&255,this.evisionConfig.sleepH=0}{const _dsRaw=$3.keyboardConfig&&$3.keyboardConfig.dsSleepTime;if(null!=_dsRaw&&_dsRaw>0){const _ds=_dsRaw===65535||_dsRaw===16777215?65535:Math.min(64800,_dsRaw);this.evisionConfig.dsSleepL=255&_ds,this.evisionConfig.dsSleepM=_ds>>8&255,this.evisionConfig.dsSleepH=0}}this.evisionConfig.scanDelay=$3.keyboardConfig.lowLatencyMode>=1?0:2}async writeKeyFunction(){0===(this.evisionConfig.dsSleepL|this.evisionConfig.dsSleepM|this.evisionConfig.dsSleepH)&&(this.evisionConfig.dsSleepL=16,this.evisionConfig.dsSleepM=14,this.evisionConfig.dsSleepH=0);0===(this.evisionConfig.sleepL|this.evisionConfig.sleepM|this.evisionConfig.sleepH)&&(this.evisionConfig.sleepL=44,this.evisionConfig.sleepM=1,this.evisionConfig.sleepH=0);await this.startCorrespond();",
    "dealKeyFunction & writeKeyFunction dsSleep"
  );

  // 7. Fix critical bug in writeKeyFunctionWireless:
  //    ATK HUB allocates a 3rd DataView (`$1`) for offsets 48..57, but mistakenly writes into the 2nd chunk's DataView (`$4.setUint8`),
  //    sending an all-zero buffer `$1` to offsets 48..63 and wiping dsSleepL/M/H to 0 on every wireless save!
  ev = replaceRegexOnce(
    ev,
    /async writeKeyFunctionWireless\(\)\{await this\.startCorrespond\(\);/,
    "async writeKeyFunctionWireless(){0===(this.evisionConfig.dsSleepL|this.evisionConfig.dsSleepM|this.evisionConfig.dsSleepH)&&(this.evisionConfig.dsSleepL=16,this.evisionConfig.dsSleepM=14,this.evisionConfig.dsSleepH=0);0===(this.evisionConfig.sleepL|this.evisionConfig.sleepM|this.evisionConfig.sleepH)&&(this.evisionConfig.sleepL=44,this.evisionConfig.sleepM=1,this.evisionConfig.sleepH=0);await this.startCorrespond();",
    "writeKeyFunctionWireless zero-sleep guard"
  );

  ev = replaceRegexOnce(
    ev,
    /const ([A-Za-z_$][\w$]*)=new DataView\(new ArrayBuffer\(this\._bufferSize\)\);for\(const\[([A-Za-z_$][\w$]*),([A-Za-z_$][\w$]*)\]of Object\.entries\(this\.fieldMap\)\)\3>=48&&\3<58&&([A-Za-z_$][\w$]*)\.setUint8\(this\._dateOffset\+\3-48,this\.evisionConfig\[\2\]\|\|0\);return await this\.transferForResult\(\(new ([A-Za-z_$][\w$]*)\)\.create\(\1,/,
    "const $1=new DataView(new ArrayBuffer(this._bufferSize));for(const[$2,$3]of Object.entries(this.fieldMap))$3>=48&&$3<58&&$1.setUint8(this._dateOffset+$3-48,this.evisionConfig[$2]||0);return await this.transferForResult((new $5).create($1,",
    "writeKeyFunctionWireless 3rd chunk buffer typo fix"
  );

  out = out.slice(0, sliceStart) + ev + out.slice(sliceEnd);
  return out + "\n" + MARKER_API;
}

function buildPerfSettingPatch(code) {
  if (code.includes(MARKER_UI)) return code;

  const anchor = code.indexOf('id:"performance-setting-sleep-time"');
  if (anchor < 0) {
    throw new Error(MSG.missingPerf);
  }

  const sliceStart = Math.max(0, anchor - 2000);
  const sliceEnd = Math.min(code.length, anchor + 1000);
  let chunk = code.slice(sliceStart, sliceEnd);

  // 1. Inject non-shadowed setup helpers right after handleSleepTime inside setup()
  chunk = replaceRegexOnce(
    chunk,
    /async function ([A-Za-z_$][\w$]*)\(([A-Za-z_$][\w$]*)\)\{([A-Za-z_$][\w$]*)\("handleSleepTime"\)&&await ([A-Za-z_$][\w$]*)\(([A-Za-z_$][\w$]*)=>\5\.sleepTime=\2,async\(\)=>\{([A-Za-z_$][\w$]*)\?await ([A-Za-z_$][\w$]*)\.setKeyboardFunction\(\{keyboardConfig:\{sleepTime:\2\}\}\):await \7\.setKeyboardFunction\(([A-Za-z_$][\w$]*)\.value\)\}\)\}/,
    '$&const _yogoHasDs=Boolean($7&&$7.evisionConfig&&"dsSleepL"in $7.evisionConfig),_yogoDsOpts=[{label:"10min",value:600},{label:"30min",value:1800},{label:"60min",value:3600},{label:"120min",value:7200},{label:"12h",value:43200},{label:"Never",value:65535}],_yogoDsVal=()=>$8.value&&$8.value.keyboardConfig&&$8.value.keyboardConfig.dsSleepTime||3600,_yogoOnDs=_v=>$3("handleSleepTime")&&$4(_k=>_k.dsSleepTime=_v,()=>$7.setKeyboardFunction($8.value));',
    "PerformancePower setup deep sleep helpers"
  );

  // 2. Append Deep Sleep UI card with automatic RU / EN reactive label detection from ATK HUB's active i18n
  chunk = replaceRegexOnce(
    chunk,
    /([A-Za-z_$][\w$]*)\.value\?\(([A-Za-z_$][\w$]*)\(\),([A-Za-z_$][\w$]*)\(([A-Za-z_$][\w$]*),\{key:2,id:"performance-setting-sleep-time",desc:([A-Za-z_$][\w$]*)\(([A-Za-z_$][\w$]*)\)\("keyboardSleepTimeDesc"\),radioButtons:[A-Za-z_$][\w$]*\.value,"step-value":[A-Za-z_$][\w$]*\.value,title:\5\(\6\)\("keyboardSleepTime"\),disabled:\5\(([A-Za-z_$][\w$]*)\),onChange:[A-Za-z_$][\w$]*\},null,8,\["desc","radioButtons","step-value","title","disabled"\]\)\):([A-Za-z_$][\w$]*)\("",!0\)/,
    '$&,_yogoHasDs?($2(),$3($4,{key:3,id:"performance-setting-deep-sleep-time",desc:/[А-Яа-яЁё]/.test($5($6)("keyboardSleepTime"))?"Отключение радиомодуля 2.4G при долгом простое":"Turn off the 2.4G wireless radio after extended inactivity",radioButtons:_yogoDsOpts,"step-value":_yogoDsVal(),title:/[А-Яа-яЁё]/.test($5($6)("keyboardSleepTime"))?"Глубокий радио-сон (2.4G)":"Deep 2.4G Radio Sleep",disabled:$5($7),onChange:_yogoOnDs},null,8,["desc","radioButtons","step-value","title","disabled"])):$8("",!0)',
    "PerformanceSetting deep sleep UI card"
  );

  const out = code.slice(0, sliceStart) + chunk + code.slice(sliceEnd);
  return out + "\n" + MARKER_UI;
}

function verifyJsSyntax(code, label, isModule) {
  const ext = isModule ? ".mjs" : ".cjs";
  const tmpFile = path.join(process.env.TEMP || ".", `yogo75_syntax_check_${process.pid}_${Date.now()}${ext}`);
  fs.writeFileSync(tmpFile, code, "utf8");
  try {
    const res = spawnSync(process.execPath, ["--check", tmpFile], { encoding: "utf8" });
    if (res.status !== 0) {
      throw new Error(MSG.syntaxError(label, res.stderr));
    }
  } finally {
    try {
      fs.unlinkSync(tmpFile);
    } catch {}
  }
}

function repackAsarStreaming(srcAsarPath, dstAsarPath, replacementsMap) {
  const { header, dataOffset: srcDataOffset } = readAsarHeader(srcAsarPath);
  const chunks = [];
  let curOffset = 0n;

  function walkNode(node, curRel) {
    if (!node.files) return;
    for (const [name, child] of Object.entries(node.files)) {
      const rel = curRel ? `${curRel}/${name}` : name;
      if (child.files) {
        walkNode(child, rel);
      } else if (!child.unpacked && child.offset !== undefined) {
        if (replacementsMap.has(rel)) {
          const newBuf = replacementsMap.get(rel);
          child.size = newBuf.length;
          child.offset = curOffset.toString();
          child.integrity = calcIntegrity(newBuf);
          chunks.push({ type: "buf", buf: newBuf });
          curOffset += BigInt(newBuf.length);
        } else {
          const origOff = Number(child.offset);
          const sz = Number(child.size);
          child.offset = curOffset.toString();
          chunks.push({ type: "slice", pos: srcDataOffset + origOff, size: sz });
          curOffset += BigInt(sz);
        }
      }
    }
  }

  walkNode(header, "");

  const jsonBytes = Buffer.from(JSON.stringify(header), "utf8");
  const paddedLen = Math.ceil(jsonBytes.length / 4) * 4;
  const pre = Buffer.alloc(16 + paddedLen, 0);
  pre.writeUInt32LE(4, 0);
  pre.writeUInt32LE(8 + paddedLen, 4);
  pre.writeUInt32LE(4 + paddedLen, 8);
  pre.writeUInt32LE(jsonBytes.length, 12);
  jsonBytes.copy(pre, 16);

  const tmpDst = `${dstAsarPath}.tmp.${process.pid}`;
  const inFd = fs.openSync(srcAsarPath, "r");
  const outFd = fs.openSync(tmpDst, "w");
  const copyBuf = Buffer.allocUnsafe(4 * 1024 * 1024);

  try {
    fs.writeSync(outFd, pre, 0, pre.length);
    for (const ch of chunks) {
      if (ch.type === "buf") {
        if (ch.buf.length > 0) fs.writeSync(outFd, ch.buf, 0, ch.buf.length);
      } else {
        let rem = ch.size;
        let pos = ch.pos;
        while (rem > 0) {
          const toRead = Math.min(rem, copyBuf.length);
          const bytesRead = fs.readSync(inFd, copyBuf, 0, toRead, pos);
          if (bytesRead <= 0) throw new Error("Unexpected EOF reading source ASAR");
          fs.writeSync(outFd, copyBuf, 0, bytesRead);
          pos += bytesRead;
          rem -= bytesRead;
        }
      }
    }
  } finally {
    fs.closeSync(inFd);
    fs.closeSync(outFd);
  }

  fs.renameSync(tmpDst, dstAsarPath);
}

function hasAnyPatchMarker(str) {
  return str.includes(MARKER_MAIN) || str.includes(MARKER_API) || str.includes(MARKER_UI) || str.includes(LEGACY_MARKER);
}

function checkStatus() {
  console.log(MSG.statusHeader);
  if (!fs.existsSync(APP_ASAR)) {
    console.log(`  resources/app.asar     : [${MSG.notFound}] ${APP_ASAR}`);
  } else {
    const buf = readFileFromAsar(APP_ASAR, "dist-electron/main/index.js");
    const isPatched = buf ? hasAnyPatchMarker(buf.toString("utf8")) : false;
    const bakExists = fs.existsSync(`${APP_ASAR}.orig.bak`);
    console.log(
      `  resources/app.asar     : [${isPatched ? MSG.patched : MSG.original}] | ${MSG.backupLabel}: ${bakExists ? MSG.yes : MSG.no}`
    );
  }

  if (!fs.existsSync(MAIN_ASAR)) {
    console.log(`  resources/main/app.asar: [${MSG.notFound}] ${MAIN_ASAR}`);
  } else {
    const { header } = readAsarHeader(MAIN_ASAR);
    const evChunk = findStaticChunkContaining(MAIN_ASAR, header, "dsSleepH:0");
    const isPatched = evChunk ? hasAnyPatchMarker(evChunk.str) : false;
    const bakExists = fs.existsSync(`${MAIN_ASAR}.orig.bak`);
    console.log(
      `  resources/main/app.asar: [${isPatched ? MSG.patched : MSG.original}] | ${MSG.backupLabel}: ${bakExists ? MSG.yes : MSG.no}`
    );
  }
}

function isLiveAppPatched() {
  const b = readFileFromAsar(APP_ASAR, "dist-electron/main/index.js");
  return b ? hasAnyPatchMarker(b.toString("utf8")) : false;
}

function isLiveMainPatched() {
  const { header } = readAsarHeader(MAIN_ASAR);
  const c = findStaticChunkContaining(MAIN_ASAR, header, "dsSleepH:0");
  return c ? hasAnyPatchMarker(c.str) : false;
}

function applyPatch() {
  for (const p of [APP_ASAR, MAIN_ASAR]) {
    if (!fs.existsSync(p)) throw new Error(MSG.fileNotFound(p));
  }

  // If ATK HUB auto-updated on disk, the live ASAR will not carry our marker -> use live ASAR and refresh .orig.bak
  const appLivePatched = isLiveAppPatched();
  const uiLivePatched = isLiveMainPatched();
  const appSrc = appLivePatched && fs.existsSync(`${APP_ASAR}.orig.bak`) ? `${APP_ASAR}.orig.bak` : APP_ASAR;
  const uiSrc = uiLivePatched && fs.existsSync(`${MAIN_ASAR}.orig.bak`) ? `${MAIN_ASAR}.orig.bak` : MAIN_ASAR;

  // 1. Prepare app.asar patch
  const mainJsRaw = readFileFromAsar(appSrc, "dist-electron/main/index.js");
  if (!mainJsRaw) throw new Error(MSG.missingMainJs);
  const mainJsPatched = buildMainElectronPatch(mainJsRaw.toString("utf8"));
  verifyJsSyntax(mainJsPatched, "dist-electron/main/index.js", false);

  // 2. Prepare main/app.asar patches
  const { header: uiHeader } = readAsarHeader(uiSrc);
  const apiChunk = findStaticChunkContaining(uiSrc, uiHeader, "dsSleepH:0,dsSleepL:0,dsSleepM:0");
  if (!apiChunk) throw new Error(MSG.missingEvision);

  const perfChunk = findStaticChunkContaining(uiSrc, uiHeader, 'id:"performance-setting-sleep-time"');
  if (!perfChunk) throw new Error(MSG.missingPerf);

  const modifiedUiFiles = new Map();
  modifiedUiFiles.set(apiChunk.rel, buildApiPatch(apiChunk.str));

  const perfInput = modifiedUiFiles.get(perfChunk.rel) ?? perfChunk.str;
  modifiedUiFiles.set(perfChunk.rel, buildPerfSettingPatch(perfInput));

  const uiBufferMap = new Map();
  for (const [rel, codeStr] of modifiedUiFiles.entries()) {
    console.log(MSG.checkingSyntax(rel));
    verifyJsSyntax(codeStr, rel, true);
    uiBufferMap.set(rel, Buffer.from(codeStr, "utf8"));
  }

  if (dryRunOut) {
    fs.mkdirSync(dryRunOut, { recursive: true });
    repackAsarStreaming(appSrc, path.join(dryRunOut, "app.asar"), new Map([["dist-electron/main/index.js", Buffer.from(mainJsPatched, "utf8")]]));
    repackAsarStreaming(uiSrc, path.join(dryRunOut, "main_app.asar"), uiBufferMap);
    console.log(MSG.dryRunOk(dryRunOut));
    return;
  }

  for (const [asarPath, alreadyPatched] of [
    [APP_ASAR, appLivePatched],
    [MAIN_ASAR, uiLivePatched],
  ]) {
    const bak = `${asarPath}.orig.bak`;
    if (!fs.existsSync(bak) || !alreadyPatched) {
      console.log(MSG.savingBackup(bak));
      fs.copyFileSync(asarPath, bak);
    }
  }

  console.log(MSG.repackingApp);
  repackAsarStreaming(`${APP_ASAR}.orig.bak`, APP_ASAR, new Map([["dist-electron/main/index.js", Buffer.from(mainJsPatched, "utf8")]]));

  console.log(MSG.repackingMain);
  repackAsarStreaming(`${MAIN_ASAR}.orig.bak`, MAIN_ASAR, uiBufferMap);

  console.log(MSG.applyOk);
}

function rollbackPatch() {
  let restored = 0;
  for (const asarPath of [APP_ASAR, MAIN_ASAR]) {
    const bak = `${asarPath}.orig.bak`;
    if (fs.existsSync(bak)) {
      console.log(MSG.restoringBackup(bak, asarPath));
      fs.copyFileSync(bak, asarPath);
      restored++;
    } else {
      console.log(MSG.backupMissingSkip(asarPath));
    }
  }
  if (restored > 0) {
    console.log(MSG.rollbackOk);
  }
}

try {
  if (cmd === "status") checkStatus();
  else if (cmd === "apply") applyPatch();
  else if (cmd === "rollback") rollbackPatch();
  else if (cmd === "help" || args.includes("--help") || args.includes("-h")) console.log(MSG.helpText);
  else throw new Error(MSG.unknownCmd(cmd));
} catch (err) {
  console.error(`\n${MSG.errorPrefix}`, err.message);
  if (pauseOnExit) {
    spawnSync("cmd.exe", ["/c", "pause"], { stdio: "inherit" });
  }
  process.exit(1);
}

if (pauseOnExit) {
  spawnSync("cmd.exe", ["/c", "pause"], { stdio: "inherit" });
}
