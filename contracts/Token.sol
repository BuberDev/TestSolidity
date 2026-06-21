// SPDX-License-Identifier: MIT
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

  mapping (address => mapping (address => uint256)) private allowances;
  mapping (address => uint256) private withdrawableDividends;

  // holderIndexes stores the holder's array index plus one. A value of zero
  // therefore means that the address is not currently in tokenHolders.
  address[] private tokenHolders;
  mapping (address => uint256) private holderIndexes;

  event Transfer(address indexed from, address indexed to, uint256 value);
  event Approval(address indexed owner, address indexed spender, uint256 value);

  // IERC20

  function allowance(address owner, address spender) external view override returns (uint256) {
    return allowances[owner][spender];
  }

  function transfer(address to, uint256 value) external override returns (bool) {
    _transfer(msg.sender, to, value);
    return true;
  }

  function approve(address spender, uint256 value) external override returns (bool) {
    allowances[msg.sender][spender] = value;
    emit Approval(msg.sender, spender, value);
    return true;
  }

  function transferFrom(address from, address to, uint256 value) external override returns (bool) {
    allowances[from][msg.sender] = allowances[from][msg.sender].sub(
      value,
      "Token: transfer amount exceeds allowance"
    );
    _transfer(from, to, value);
    emit Approval(from, msg.sender, allowances[from][msg.sender]);
    return true;
  }

  // IMintableToken

  function mint() external payable override {
    require(msg.value > 0, "Token: no ETH supplied");

    if (balanceOf[msg.sender] == 0) {
      _addHolder(msg.sender);
    }

    balanceOf[msg.sender] = balanceOf[msg.sender].add(msg.value);
    totalSupply = totalSupply.add(msg.value);

    emit Transfer(address(0), msg.sender, msg.value);
  }

  function burn(address payable dest) external override {
    uint256 value = balanceOf[msg.sender];
    if (value == 0) {
      return;
    }

    balanceOf[msg.sender] = 0;
    totalSupply = totalSupply.sub(value);
    _removeHolder(msg.sender);

    emit Transfer(msg.sender, address(0), value);

    (bool success, ) = dest.call{value: value}("");
    require(success, "Token: ETH transfer failed");
  }

  // IDividends

  function getNumTokenHolders() external view override returns (uint256) {
    return tokenHolders.length;
  }

  function getTokenHolder(uint256 index) external view override returns (address) {
    if (index == 0 || index > tokenHolders.length) {
      return address(0);
    }
    return tokenHolders[index - 1];
  }

  function recordDividend() external payable override {
    require(msg.value > 0, "Token: no ETH supplied");
    require(totalSupply > 0, "Token: no token holders");

    for (uint256 i = 0; i < tokenHolders.length; i = i.add(1)) {
      address holder = tokenHolders[i];
      uint256 dividend = msg.value.mul(balanceOf[holder]).div(totalSupply);
      withdrawableDividends[holder] = withdrawableDividends[holder].add(dividend);
    }
  }

  function getWithdrawableDividend(address payee) external view override returns (uint256) {
    return withdrawableDividends[payee];
  }

  function withdrawDividend(address payable dest) external override {
    uint256 value = withdrawableDividends[msg.sender];
    if (value == 0) {
      return;
    }

    withdrawableDividends[msg.sender] = 0;

    (bool success, ) = dest.call{value: value}("");
    require(success, "Token: ETH transfer failed");
  }

  function _transfer(address from, address to, uint256 value) private {
    require(to != address(0), "Token: transfer to the zero address");

    uint256 fromBalance = balanceOf[from];
    require(fromBalance >= value, "Token: transfer amount exceeds balance");

    // A self-transfer changes neither balances nor holder membership.
    if (from == to) {
      emit Transfer(from, to, value);
      return;
    }

    balanceOf[from] = fromBalance.sub(value);

    if (value > 0 && balanceOf[to] == 0) {
      _addHolder(to);
    }
    balanceOf[to] = balanceOf[to].add(value);

    if (balanceOf[from] == 0) {
      _removeHolder(from);
    }

    emit Transfer(from, to, value);
  }

  function _addHolder(address holder) private {
    require(holderIndexes[holder] == 0, "Token: holder already exists");
    tokenHolders.push(holder);
    holderIndexes[holder] = tokenHolders.length;
  }

  function _removeHolder(address holder) private {
    uint256 storedIndex = holderIndexes[holder];
    require(storedIndex != 0, "Token: holder does not exist");

    uint256 index = storedIndex - 1;
    uint256 lastIndex = tokenHolders.length - 1;

    if (index != lastIndex) {
      address lastHolder = tokenHolders[lastIndex];
      tokenHolders[index] = lastHolder;
      holderIndexes[lastHolder] = index + 1;
    }

    tokenHolders.pop();
    delete holderIndexes[holder];
  }
}
