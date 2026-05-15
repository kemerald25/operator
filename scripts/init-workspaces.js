const fs = require('fs');
const path = require('path');

const packagesDir = path.join(__dirname, 'packages');
const appsDir = path.join(__dirname, 'apps');

const initPackage = (dirPath, namePrefix) => {
  if (!fs.existsSync(dirPath)) return;
  const items = fs.readdirSync(dirPath);
  for (const item of items) {
    const itemPath = path.join(dirPath, item);
    if (fs.statSync(itemPath).isDirectory()) {
      const pkgName = `@operator/${item}`;
      const pkgJson = {
        name: pkgName,
        version: "1.0.0",
        main: "src/index.ts",
        types: "src/index.ts",
        scripts: {
          build: "tsc",
          dev: "tsc -w"
        },
        dependencies: {},
        devDependencies: {}
      };
      const pkgJsonPath = path.join(itemPath, 'package.json');
      fs.writeFileSync(pkgJsonPath, JSON.stringify(pkgJson, null, 2));

      const tsConfig = {
        extends: "../../tsconfig.base.json",
        compilerOptions: {
          outDir: "./dist"
        },
        include: ["src/**/*"]
      };
      const tsConfigPath = path.join(itemPath, 'tsconfig.json');
      fs.writeFileSync(tsConfigPath, JSON.stringify(tsConfig, null, 2));
      
      const indexTsPath = path.join(itemPath, 'src', 'index.ts');
      if (!fs.existsSync(indexTsPath)) {
        fs.writeFileSync(indexTsPath, `export const name = '${pkgName}';\n`);
      }
    }
  }
};

initPackage(packagesDir, '@operator/');
initPackage(appsDir, '@operator/');
console.log('Done initializing packages and apps.');
