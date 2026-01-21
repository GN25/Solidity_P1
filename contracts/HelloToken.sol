// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Permit.sol";

/// @title HelloToken - ERC20 with vesting, access control, and pause features
/// @notice Supports minting, burning, pausing, blacklisting, and time-based token vesting
contract HelloToken is ERC20Permit, ERC20Burnable, AccessControl, Pausable{

    /// @notice Tracks how tokens vest over time for a user
    struct VestingSchedule {
        uint256 total;      // Total tokens to vest
        uint256 released;   // Already claimed
        uint256 start;      // When vesting started
        uint256 duration;   // How long vesting lasts
        uint256 cliff;      // Minimum time before any release
        
    }

    /// @notice Who can mint tokens
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    /// @notice Who can pause/unpause
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");
    /// @notice Max tokens that can ever exist
    uint256 public immutable supplyCap;
    event VestingCreated(address indexed beneficiary, uint256 total, uint256 start, uint256 duration);
    event TokensReleased(address indexed beneficiary, uint256 amount);
    event Blacklisted(address indexed user);
    event Unblacklisted(address indexed user);
    mapping (address => bool) private isBlacklisted;
    mapping (address => VestingSchedule) private vesting;

    /// @notice Deploy the token and set things up
    /// @param name Token name (e.g., "Hello Token")
    /// @param symbol Token symbol (e.g., "HLO")
    /// @param initialSupply Tokens minted immediately to deployer
    /// @param _supplyCap Maximum total supply
    /// @param admin Gets all admin roles
    constructor(string memory name, string memory symbol, uint initialSupply, uint _supplyCap, address admin) ERC20(name, symbol) ERC20Permit(name) {
        require(admin != address(0), "HelloToken: Admin cannot be 0 address in constructor");
        require(_supplyCap > 0, "Supply Cap must be greater than 0");
        require(_supplyCap >= initialSupply, "Initial supply cannot be greater than Supply Cap.");
        supplyCap = _supplyCap;
        _mint(msg.sender, initialSupply);
        grantRole(DEFAULT_ADMIN_ROLE, admin);
        grantRole(MINTER_ROLE, admin);
        grantRole(PAUSER_ROLE, admin);
    }

    /// @notice Mint new tokens (requires MINTER_ROLE, respects cap)
    /// @param to Who receives the tokens
    /// @param quantity How many to mint
    function mint(address to, uint256 quantity) public onlyRole(MINTER_ROLE){
        require(totalSupply() + quantity <= supplyCap, "Supply cap exceeded");
        _mint(to, quantity);
    }

    /// @notice Emergency stop - freezes all transfers (requires PAUSER_ROLE)
    function pause() public onlyRole(PAUSER_ROLE){
        _pause();
    }

    /// @notice Resume normal operations after pause (requires PAUSER_ROLE)
    function unpause() public onlyRole(PAUSER_ROLE){
        _unpause();
    }

    /// @dev Enforces pause and blacklist on all balance changes
    function _update(address from, address to, uint256 value) internal override whenNotPaused{
        require(!isBlacklisted[from] && !isBlacklisted[to], "There is a member in this operation who is banned");
        super._update(from, to, value);
    }

    /// @notice Rescue tokens accidentally sent here (admin only, not HelloTokens)
    /// @param tokenAddress Which token to rescue
    /// @param quantity How much to rescue
    function recoverERC20(address tokenAddress, uint256 quantity) public onlyRole(DEFAULT_ADMIN_ROLE){
        require(tokenAddress != address(this), "Cannot recover own tokens");
        require(ERC20Permit(tokenAddress).transfer(msg.sender, quantity), "Transfer failed");
    }

    /// @notice Ban an address from all transfers (admin only)
    /// @param user Address to ban
    function addToBlacklist(address user) public onlyRole(DEFAULT_ADMIN_ROLE){
        require(user != address(0), "Invalid address");
        isBlacklisted[user] = true;
        emit Blacklisted(user);
    }

    /// @notice Unban an address (admin only)
    /// @param user Address to unban
    function removeFromBlacklist(address user) public onlyRole(DEFAULT_ADMIN_ROLE){
        isBlacklisted[user] = false;
        emit Unblacklisted(user);
    }

    /// @notice Lock tokens to release gradually over time (admin only, one per user)
    /// @param user Who gets the vested tokens
    /// @param total Total tokens to vest
    /// @param duration Vesting period in seconds
    /// @param cliff Minimum wait before first release
    function createVesting(address user, uint256 total, uint256 duration, uint256 cliff) public onlyRole(DEFAULT_ADMIN_ROLE){

        require(user != address(0), "Invalid address");
        require(vesting[user].total == 0, "Vesting already exists.");
        require(total > 0, "Total must be greater than 0");
        require(duration > cliff && duration > 0, "Duration must be greater than the cliff and greater than 0");
        require(balanceOf(msg.sender) >= total, "Insufficient balance for vesting");
        _transfer(msg.sender, address(this), total);

        vesting[user] = VestingSchedule({
        total: total,
        released: 0,
        start: block.timestamp,
        duration: duration,
        cliff: cliff
        });

        emit VestingCreated(user, total, block.timestamp, duration);

    }

    /// @notice Claim your vested tokens (whatever's available now)
    function release() public{

        VestingSchedule storage schedule = vesting[msg.sender];
        uint256 elapsed = block.timestamp - schedule.start;

        require(elapsed >= schedule.cliff, "Cliff must be smaller or equal than elapsed time.");
        if(elapsed > schedule.duration) elapsed = schedule.duration;

        uint256 vested = (schedule.total * elapsed)/schedule.duration;
        uint256 releasable = vested - schedule.released;
        require(releasable > 0, "No tokens available to release");
        schedule.released += releasable;
        _transfer(address(this), msg.sender, releasable);
        emit TokensReleased(msg.sender, releasable);

    }

    /// @dev ERC165 interface detection
    function supportsInterface(bytes4 interfaceId) public view override(AccessControl) returns (bool){
        return super.supportsInterface(interfaceId);
    }

    /// @notice Check someone's vesting details
    function getVestingSchedule(address user) external view returns(VestingSchedule memory){
        return vesting[user];
    }

    /// @notice Check how many tokens someone can claim right now
    function releasableAmount(address user) external view returns (uint256) {
        
        VestingSchedule memory schedule = vesting[user];
        if (schedule.total == 0) return 0;
        
        uint256 elapsed = block.timestamp - schedule.start;
        if (elapsed < schedule.cliff) return 0;
        if (elapsed > schedule.duration) elapsed = schedule.duration;
        
        uint256 vested = (schedule.total * elapsed) / schedule.duration;
        return vested - schedule.released;
    }

}