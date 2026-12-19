// Déploie CertiChain, accrédite une première université et écrit l'adresse + l'ABI
// dans ../backend/deployment.json pour que le backend les utilise.
const fs = require("fs");
const path = require("path");
const hre = require("hardhat");

async function main() {
  const [authority, university] = await hre.ethers.getSigners();
  const Factory = await hre.ethers.getContractFactory("CertiChain");
  // nonce "latest" : remplace une éventuelle transaction restée bloquée (prix trop bas)
  let nonce = await hre.ethers.provider.getTransactionCount(authority.address, "latest");
  const contract = await Factory.deploy({ nonce: nonce++ });
  console.log(`Transaction envoyée : ${contract.deploymentTransaction().hash}`);
  await contract.waitForDeployment();
  const address = await contract.getAddress();
  console.log(`CertiChain déployé à ${address} (réseau ${hre.network.name})`);

  // En local, le compte n°1 de Hardhat joue l'université. Sur Amoy, le déployeur fait les deux rôles.
  const issuer = university ?? authority;
  const tx = await contract.addIssuer(issuer.address, "Institut Supérieur d'Informatique",
    issuer.address === authority.address ? { nonce: nonce++ } : {});
  await tx.wait();
  console.log(`Université accréditée : ${issuer.address}`);

  const artifact = await hre.artifacts.readArtifact("CertiChain");
  const out = {
    network: hre.network.name,
    chainId: Number((await hre.ethers.provider.getNetwork()).chainId),
    address,
    authority: authority.address,
    defaultIssuer: issuer.address,
    abi: artifact.abi,
  };
  const target = path.join(__dirname, "..", "..", "backend", "deployment.json");
  fs.writeFileSync(target, JSON.stringify(out, null, 2));
  console.log(`Écrit : ${target}`);
}

main().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});
