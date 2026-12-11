// 執行 ZCLAIM_BATCH 報表，並把 WRITE 的內容印到終端機
import { initializeABAP } from "./output/init.mjs";
await initializeABAP();
const prog = await import("./output/project/zclaim_batch.prog.mjs");
await prog.$main();
console.log(abap.console.get());
