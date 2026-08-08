#!/usr/bin/env node

/**
 * CLI Installer for factor-analysis-expert Agent Skill
 * Usage: npx factor-analysis-expert [--local]
 */

const fs = require('fs');
const path = require('path');
const os = require('os');
const { execSync } = require('child_process');

const SKILL_NAME = 'factor-analysis-expert';
const isLocal = process.argv.includes('--local') || process.argv.includes('--project');

// Determine destination path
const homeDir = os.homedir();
const destDir = isLocal
  ? path.join(process.cwd(), '.agents', 'skills', SKILL_NAME)
  : path.join(homeDir, '.gemini', 'config', 'skills', SKILL_NAME);

// Package root directory (where this script lives)
const srcDir = path.resolve(__dirname, '..');

const itemsToCopy = ['SKILL.md', 'references', 'scripts', 'agents', 'examples'];

function copyRecursiveSync(src, dest) {
  const exists = fs.existsSync(src);
  const stats = exists && fs.statSync(src);
  const isDirectory = exists && stats.isDirectory();

  if (isDirectory) {
    if (!fs.existsSync(dest)) {
      fs.mkdirSync(dest, { recursive: true });
    }
    fs.readdirSync(src).forEach((childItemName) => {
      copyRecursiveSync(
        path.join(src, childItemName),
        path.join(dest, childItemName)
      );
    });
  } else if (exists) {
    const destDirName = path.dirname(dest);
    if (!fs.existsSync(destDirName)) {
      fs.mkdirSync(destDirName, { recursive: true });
    }
    fs.copyFileSync(src, dest);
  }
}

console.log(`\n📊 Installing Agent Skill: \x1b[36m${SKILL_NAME}\x1b[0m...\n`);

try {
  // Ensure target folder exists and copy items
  fs.mkdirSync(destDir, { recursive: true });

  for (const item of itemsToCopy) {
    const srcPath = path.join(srcDir, item);
    const destPath = path.join(destDir, item);
    if (fs.existsSync(srcPath)) {
      copyRecursiveSync(srcPath, destPath);
    }
  }

  console.log(`\x1b[32m✔ Successfully installed to:\x1b[0m\n  ${destDir}\n`);

  // Check R installation status
  let rInstalled = false;
  try {
    execSync('Rscript --version', { stdio: 'ignore' });
    rInstalled = true;
  } catch (e) {
    rInstalled = false;
  }

  if (rInstalled) {
    console.log(`\x1b[32m✔ R runtime detected (Rscript is available).\x1b[0m`);
  } else {
    console.log(`\x1b[33m⚠ Note: Rscript was not found in your PATH.\x1b[0m`);
    console.log(`  Raw data estimation requires R (with psych, lavaan, jsonlite).`);
    console.log(`  Existing SPSS/JASP output interpretation works without R.\n`);
  }

  console.log(`\x1b[35m🚀 How to use:\x1b[0m`);
  console.log(`  Simply ask your Agent: "幫我對 survey.csv 跑 EFA 因素分析並撰寫報告"\n`);

} catch (err) {
  console.error(`\x1b[31m✖ Installation failed:\x1b[0m`, err.message);
  process.exit(1);
}
