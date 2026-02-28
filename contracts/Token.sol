pragma solidity 0.7.0;

import "./IERC20.sol";
import "./IMintableToken.sol";
import "./IDividends.sol";
import "./SafeMath.sol";

contract Token is IERC20, IMintableToken, IDividends {
  // ------------------------------------------ //
  // ----- BEGIN: DO NOT EDIT THIS SECTION ---- //
  // ------------------------------------------ //
  using SafeMath for uint256;
  uint256 public totalSupply;
  uint256 public decimals = 18;
  string public name = "Test token";
  string public symbol = "TEST";
  mapping (address => uint256) public balanceOf;
  // ------------------------------------------ //
  // ----- END: DO NOT EDIT THIS SECTION ------ //  
  // ------------------------------------------ //

  // ERC20 allowance
  mapping(address => mapping(address => uint256)) private _allowance;

  // Holder list for dividend distribution (1-based index; 0 = not a holder)
  address[] private _holders;
  mapping(address => uint256) private _holderIndex;

  // Per-address withdrawable dividend (ETH)
  mapping(address => uint256) private _withdrawableDividend;

  function _addHolder(address addr) private {
    if (balanceOf[addr] > 0 && _holderIndex[addr] == 0) {
      _holders.push(addr);
      _holderIndex[addr] = _holders.length;
    }
  }

  function _removeHolder(address addr) private {
    if (balanceOf[addr] == 0 && _holderIndex[addr] != 0) {
      uint256 idx = _holderIndex[addr];
      address last = _holders[_holders.length - 1];
      _holders[idx - 1] = last;
      _holderIndex[last] = idx;
      _holders.pop();
      _holderIndex[addr] = 0;
    }
  }

  // IERC20

  function allowance(address owner, address spender) external view override returns (uint256) {
    return _allowance[owner][spender];
  }

  function transfer(address to, uint256 value) external override returns (bool) {
    require(balanceOf[msg.sender] >= value, "insufficient balance");
    balanceOf[msg.sender] = balanceOf[msg.sender].sub(value);
    balanceOf[to] = balanceOf[to].add(value);
    _removeHolder(msg.sender);
    _addHolder(to);
    return true;
  }

  function approve(address spender, uint256 value) external override returns (bool) {
    _allowance[msg.sender][spender] = value;
    return true;
  }

  function transferFrom(address from, address to, uint256 value) external override returns (bool) {
    require(balanceOf[from] >= value, "insufficient balance");
    require(_allowance[from][msg.sender] >= value, "insufficient allowance");
    balanceOf[from] = balanceOf[from].sub(value);
    _allowance[from][msg.sender] = _allowance[from][msg.sender].sub(value);
    balanceOf[to] = balanceOf[to].add(value);
    _removeHolder(from);
    _addHolder(to);
    return true;
  }

  // IMintableToken

  function mint() external payable override {
    require(msg.value > 0, "must send ETH");
    balanceOf[msg.sender] = balanceOf[msg.sender].add(msg.value);
    totalSupply = totalSupply.add(msg.value);
    _addHolder(msg.sender);
  }

  function burn(address payable dest) external override {
    uint256 amount = balanceOf[msg.sender];
    require(amount > 0, "nothing to burn");
    balanceOf[msg.sender] = 0;
    totalSupply = totalSupply.sub(amount);
    _removeHolder(msg.sender);
    dest.transfer(amount);
  }

  // IDividends

  function getNumTokenHolders() external view override returns (uint256) {
    return _holders.length;
  }

  function getTokenHolder(uint256 index) external view override returns (address) {
    if (index < 1 || index > _holders.length) {
      return address(0);
    }
    return _holders[index - 1];
  }

  function recordDividend() external payable override {
    require(msg.value > 0, "must send ETH");
    uint256 supply = totalSupply;
    require(supply > 0, "no supply");
    for (uint256 i = 0; i < _holders.length; i++) {
      address h = _holders[i];
      uint256 share = balanceOf[h].mul(msg.value).div(supply);
      _withdrawableDividend[h] = _withdrawableDividend[h].add(share);
    }
  }

  function getWithdrawableDividend(address payee) external view override returns (uint256) {
    return _withdrawableDividend[payee];
  }

  function withdrawDividend(address payable dest) external override {
    uint256 amount = _withdrawableDividend[msg.sender];
    _withdrawableDividend[msg.sender] = 0;
    dest.transfer(amount);
  }
}