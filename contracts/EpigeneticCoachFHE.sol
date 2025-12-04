// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import { FHE, euint32, ebool } from "@fhevm/solidity/lib/FHE.sol";
import { SepoliaConfig } from "@fhevm/solidity/config/ZamaConfig.sol";

contract EpigeneticCoachFHE is SepoliaConfig {
    struct EncryptedDNA {
        uint256 id;
        euint32 encryptedGeneData;      // Encrypted gene sequence data
        euint32 encryptedMethylation;   // Encrypted methylation levels
        euint32 encryptedBiomarkers;    // Encrypted health biomarkers
        uint256 timestamp;
    }
    
    struct EncryptedLifestyle {
        euint32 encryptedActivity;       // Encrypted activity level
        euint32 encryptedDiet;           // Encrypted diet quality
        euint32 encryptedStress;         // Encrypted stress levels
    }
    
    struct Recommendation {
        euint32 encryptedDietAdvice;
        euint32 encryptedExerciseAdvice;
        euint32 encryptedSupplementAdvice;
        bool isGenerated;
    }

    uint256 public dnaProfileCount;
    mapping(uint256 => EncryptedDNA) public dnaProfiles;
    mapping(address => EncryptedLifestyle) public lifestyleData;
    mapping(uint256 => Recommendation) public recommendations;
    
    mapping(uint256 => uint256) private requestToProfileId;
    
    event DNAProfileSubmitted(uint256 indexed id, uint256 timestamp);
    event LifestyleDataUpdated(address indexed user);
    event RecommendationGenerated(uint256 indexed profileId, uint256 timestamp);
    event DecryptionRequested(uint256 indexed id);
    
    modifier onlyOwner(uint256 profileId) {
        _;
    }
    
    function submitEncryptedDNA(
        euint32 encryptedGeneData,
        euint32 encryptedMethylation,
        euint32 encryptedBiomarkers
    ) public {
        dnaProfileCount += 1;
        uint256 newId = dnaProfileCount;
        
        dnaProfiles[newId] = EncryptedDNA({
            id: newId,
            encryptedGeneData: encryptedGeneData,
            encryptedMethylation: encryptedMethylation,
            encryptedBiomarkers: encryptedBiomarkers,
            timestamp: block.timestamp
        });
        
        emit DNAProfileSubmitted(newId, block.timestamp);
    }
    
    function updateLifestyleData(
        euint32 encryptedActivity,
        euint32 encryptedDiet,
        euint32 encryptedStress
    ) public {
        lifestyleData[msg.sender] = EncryptedLifestyle({
            encryptedActivity: encryptedActivity,
            encryptedDiet: encryptedDiet,
            encryptedStress: encryptedStress
        });
        
        emit LifestyleDataUpdated(msg.sender);
    }
    
    function generateRecommendation(uint256 profileId) public onlyOwner(profileId) {
        EncryptedDNA storage dna = dnaProfiles[profileId];
        EncryptedLifestyle storage lifestyle = lifestyleData[msg.sender];
        
        // Generate personalized recommendations using FHE operations
        euint32 dietScore = FHE.add(
            FHE.mul(dna.encryptedMethylation, FHE.asEuint32(3)),
            FHE.mul(lifestyle.encryptedDiet, FHE.asEuint32(2))
        );
        
        euint32 exerciseScore = FHE.add(
            FHE.div(dna.encryptedBiomarkers, FHE.asEuint32(2)),
            lifestyle.encryptedActivity
        );
        
        euint32 supplementScore = FHE.add(
            FHE.mul(dna.encryptedGeneData, FHE.asEuint32(2)),
            FHE.div(lifestyle.encryptedStress, FHE.asEuint32(3))
        );
        
        recommendations[profileId] = Recommendation({
            encryptedDietAdvice: dietScore,
            encryptedExerciseAdvice: exerciseScore,
            encryptedSupplementAdvice: supplementScore,
            isGenerated: true
        });
        
        emit RecommendationGenerated(profileId, block.timestamp);
    }
    
    function requestDNADecryption(uint256 profileId) public onlyOwner(profileId) {
        EncryptedDNA storage dna = dnaProfiles[profileId];
        
        bytes32[] memory ciphertexts = new bytes32[](3);
        ciphertexts[0] = FHE.toBytes32(dna.encryptedGeneData);
        ciphertexts[1] = FHE.toBytes32(dna.encryptedMethylation);
        ciphertexts[2] = FHE.toBytes32(dna.encryptedBiomarkers);
        
        uint256 reqId = FHE.requestDecryption(ciphertexts, this.decryptDNA.selector);
        requestToProfileId[reqId] = profileId;
        
        emit DecryptionRequested(profileId);
    }
    
    function decryptDNA(
        uint256 requestId,
        bytes memory cleartexts,
        bytes memory proof
    ) public {
        uint256 profileId = requestToProfileId[requestId];
        require(profileId != 0, "Invalid request");
        
        FHE.checkSignatures(requestId, cleartexts, proof);
        
        // Process decrypted DNA data as needed
        uint32[] memory dnaData = abi.decode(cleartexts, (uint32[]));
    }
    
    function requestRecommendationDecryption(uint256 profileId) public onlyOwner(profileId) {
        Recommendation storage rec = recommendations[profileId];
        require(rec.isGenerated, "Recommendation not generated");
        
        bytes32[] memory ciphertexts = new bytes32[](3);
        ciphertexts[0] = FHE.toBytes32(rec.encryptedDietAdvice);
        ciphertexts[1] = FHE.toBytes32(rec.encryptedExerciseAdvice);
        ciphertexts[2] = FHE.toBytes32(rec.encryptedSupplementAdvice);
        
        uint256 reqId = FHE.requestDecryption(ciphertexts, this.decryptRecommendation.selector);
        requestToProfileId[reqId] = profileId;
    }
    
    function decryptRecommendation(
        uint256 requestId,
        bytes memory cleartexts,
        bytes memory proof
    ) public {
        uint256 profileId = requestToProfileId[requestId];
        require(profileId != 0, "Invalid request");
        
        FHE.checkSignatures(requestId, cleartexts, proof);
        
        // Process decrypted recommendation data
        uint32[] memory advice = abi.decode(cleartexts, (uint32[]));
    }
    
    function getRecommendationStatus(uint256 profileId) public view returns (bool) {
        return recommendations[profileId].isGenerated;
    }
    
    function calculateHealthScore(uint256 profileId) public view returns (euint32) {
        EncryptedDNA storage dna = dnaProfiles[profileId];
        EncryptedLifestyle storage lifestyle = lifestyleData[msg.sender];
        
        return FHE.add(
            FHE.add(
                FHE.mul(dna.encryptedBiomarkers, FHE.asEuint32(4)),
                FHE.mul(lifestyle.encryptedActivity, FHE.asEuint32(3))
            ),
            FHE.div(lifestyle.encryptedStress, FHE.asEuint32(2))
        );
    }
    
    function requestHealthScoreDecryption(uint256 profileId) public onlyOwner(profileId) {
        euint32 score = calculateHealthScore(profileId);
        
        bytes32[] memory ciphertexts = new bytes32[](1);
        ciphertexts[0] = FHE.toBytes32(score);
        
        uint256 reqId = FHE.requestDecryption(ciphertexts, this.decryptHealthScore.selector);
        requestToProfileId[reqId] = profileId;
    }
    
    function decryptHealthScore(
        uint256 requestId,
        bytes memory cleartexts,
        bytes memory proof
    ) public {
        uint256 profileId = requestToProfileId[requestId];
        require(profileId != 0, "Invalid request");
        
        FHE.checkSignatures(requestId, cleartexts, proof);
        
        // Process decrypted health score
        uint32 score = abi.decode(cleartexts, (uint32));
    }
}