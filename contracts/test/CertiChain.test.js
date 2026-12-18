const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("CertiChain", function () {
  let contract, authority, uni, other, root;

  beforeEach(async () => {
    [authority, uni, other] = await ethers.getSigners();
    contract = await (await ethers.getContractFactory("CertiChain")).deploy();
    await contract.addIssuer(uni.address, "ISI");
    root = ethers.keccak256(ethers.toUtf8Bytes("diplome-yasmine"));
  });

  it("une université accréditée émet un diplôme vérifiable", async () => {
    await expect(contract.connect(uni).issue(root)).to.emit(contract, "DiplomaIssued");
    const v = await contract.verify(root);
    expect(v.exists).to.equal(true);
    expect(v.issuer).to.equal(uni.address);
    expect(v.issuerName).to.equal("ISI");
    expect(v.revoked).to.equal(false);
    expect(v.issuerActive).to.equal(true);
  });

  it("refuse une université non accréditée (fausse université)", async () => {
    await expect(contract.connect(other).issue(root)).to.be.revertedWithCustomError(contract, "NotActiveIssuer");
  });

  it("refuse d'émettre deux fois le même diplôme", async () => {
    await contract.connect(uni).issue(root);
    await expect(contract.connect(uni).issue(root)).to.be.revertedWithCustomError(contract, "AlreadyIssued");
  });

  it("seule l'autorité accrédite", async () => {
    await expect(contract.connect(other).addIssuer(other.address, "Fake")).to.be.revertedWithCustomError(contract, "NotAuthority");
  });

  it("révocation avec motif, uniquement par l'émetteur", async () => {
    await contract.connect(uni).issue(root);
    await expect(contract.connect(other).revoke(root, "x")).to.be.revertedWithCustomError(contract, "NotOriginalIssuer");
    await contract.connect(uni).revoke(root, "Erreur de saisie");
    const v = await contract.verify(root);
    expect(v.revoked).to.equal(true);
    expect(v.revokeReason).to.equal("Erreur de saisie");
  });

  it("émission par lot", async () => {
    const roots = [1, 2, 3].map((i) => ethers.keccak256(ethers.toUtf8Bytes(`d${i}`)));
    await contract.connect(uni).issueBatch(roots);
    for (const r of roots) expect((await contract.verify(r)).exists).to.equal(true);
  });

  it("un diplôme inconnu n'existe pas", async () => {
    const v = await contract.verify(ethers.ZeroHash);
    expect(v.exists).to.equal(false);
  });

  it("retirer l'accréditation se voit à la vérification", async () => {
    await contract.connect(uni).issue(root);
    await contract.removeIssuer(uni.address);
    expect((await contract.verify(root)).issuerActive).to.equal(false);
  });
});
