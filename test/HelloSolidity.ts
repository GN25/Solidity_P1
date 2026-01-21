import { expect } from "chai";
import { network } from "hardhat";

const { ethers } = await network.connect();

describe("HelloSolidity", function(){

    it("Should return the current greeting", async function (){

        const helloSol = await ethers.deployContract("HelloSolidity");
        expect(await helloSol.getGreet()).to.equal("Hello, Solidity!");

    })

    it("Should set the greeting to 'Hello, Human' ", async function (){

        const helloSol = await ethers.deployContract("HelloSolidity");
        await helloSol.setGreet("Hello, Human");
        expect(await helloSol.greet()).to.equal("Hello, Human");

    })
})