import { seedDemoData } from "../lib/retraced-demo.mjs";

async function main() {
  console.log("Waiting for Retraced and publishing sample audit events...");
  const eventIds = await seedDemoData();
  console.log(`Published ${eventIds.length} sample events.`);
}

main().catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});
