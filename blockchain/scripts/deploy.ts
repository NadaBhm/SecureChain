
import { writeFileSync } from "node:fs";
import { artifacts, network } from "hardhat";

async function main() {
  const { ethers, networkName } = await network.connect();

  const [admin] = await ethers.getSigners();

  console.log("Deploying SecureChain...");
  console.log("Admin address:", admin.address);

  const contract = await ethers.deployContract("SecureChain", [
    admin.address,
  ]);

  await contract.waitForDeployment();

  console.log("SecureChain deployed successfully!");
  const contractAddress = await contract.getAddress();
  console.log("Contract address:", contractAddress);

  const { abi } = await artifacts.readArtifact("SecureChain");
  writeFileSync("../backend/app/SecureChain.abi.json", JSON.stringify(abi, null, 2));
  writeFileSync("deployment.json",
    JSON.stringify({ network: networkName, contractAddress }, null, 2));
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
