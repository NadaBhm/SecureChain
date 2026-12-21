
import { network } from "hardhat";

async function main() {
  const { ethers } = await network.connect();

  const [admin] = await ethers.getSigners();

  console.log("Deploying SecureChain...");
  console.log("Admin address:", admin.address);

  const contract = await ethers.deployContract("SecureChain", [
    admin.address,
  ]);

  await contract.waitForDeployment();

  console.log("SecureChain deployed successfully!");
  console.log("Contract address:", await contract.getAddress());
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
