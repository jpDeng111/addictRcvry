import express, { Request, Response, Router } from 'express';
import User from '../models/User';
import { generateToken, authMiddleware, AuthRequest } from '../middleware/auth';
import bcrypt from 'bcryptjs';
import { v4 as uuidv4 } from 'uuid';

const router: Router = express.Router();

// In-memory storage for when MongoDB is not available
interface InMemoryUser {
  _id: string;
  email: string;
  password: string;
  username: string;
  createdAt: Date;
  updatedAt: Date;
}

const inMemoryUsers: Map<string, InMemoryUser> = new Map();
let useInMemory = false;

// Check MongoDB connection
const checkMongoConnection = async (): Promise<boolean> => {
  try {
    const mongoose = await import('mongoose');
    return mongoose.default.connection.readyState === 1;
  } catch {
    return false;
  }
};

// @route   POST /api/auth/register
// @desc    Register a new user
// @access  Public
router.post('/register', async (req: Request, res: Response): Promise<void> => {
  try {
    const { email, password, username } = req.body;
    
    // Validate input
    if (!email || !password || !username) {
      res.status(400).json({
        success: false,
        message: 'Please provide email, password, and username'
      });
      return;
    }

    const isMongoConnected = await checkMongoConnection();
    
    if (isMongoConnected) {
      // Use MongoDB
      const existingUser = await User.findOne({ email: email.toLowerCase() });
      
      if (existingUser) {
        res.status(400).json({
          success: false,
          message: 'User with this email already exists'
        });
        return;
      }
      
      const user = new User({
        email: email.toLowerCase(),
        password,
        username
      });
      
      await user.save();
      
      const token = generateToken(user._id.toString(), user.email);
      
      res.status(201).json({
        success: true,
        message: 'User registered successfully',
        data: {
          user: {
            id: user._id,
            email: user.email,
            username: user.username,
            createdAt: user.createdAt
          },
          token
        }
      });
    } else {
      // Use in-memory storage
      console.log('Using in-memory storage for registration');
      
      const emailLower = email.toLowerCase();
      for (const user of inMemoryUsers.values()) {
        if (user.email === emailLower) {
          res.status(400).json({
            success: false,
            message: 'User with this email already exists'
          });
          return;
        }
      }
      
      const salt = await bcrypt.genSalt(10);
      const hashedPassword = await bcrypt.hash(password, salt);
      
      const userId = uuidv4();
      const now = new Date();
      const newUser: InMemoryUser = {
        _id: userId,
        email: emailLower,
        password: hashedPassword,
        username,
        createdAt: now,
        updatedAt: now
      };
      
      inMemoryUsers.set(userId, newUser);
      
      const token = generateToken(userId, emailLower);
      
      res.status(201).json({
        success: true,
        message: 'User registered successfully (in-memory mode)',
        data: {
          user: {
            id: userId,
            email: emailLower,
            username,
            createdAt: now
          },
          token
        }
      });
    }
  } catch (error: any) {
    console.error('Register error:', error);
    
    if (error.name === 'ValidationError') {
      const messages = Object.values(error.errors).map((err: any) => err.message);
      res.status(400).json({
        success: false,
        message: messages.join(', ')
      });
      return;
    }
    
    res.status(500).json({
      success: false,
      message: 'Server error during registration'
    });
  }
});

// @route   POST /api/auth/login
// @desc    Login user and return token
// @access  Public
router.post('/login', async (req: Request, res: Response): Promise<void> => {
  try {
    const { email, password } = req.body;
    
    if (!email || !password) {
      res.status(400).json({
        success: false,
        message: 'Please provide email and password'
      });
      return;
    }

    const isMongoConnected = await checkMongoConnection();
    
    if (isMongoConnected) {
      // Use MongoDB
      const user = await User.findOne({ email: email.toLowerCase() });
      
      if (!user) {
        res.status(401).json({
          success: false,
          message: 'Invalid credentials'
        });
        return;
      }
      
      const isMatch = await user.comparePassword(password);
      
      if (!isMatch) {
        res.status(401).json({
          success: false,
          message: 'Invalid credentials'
        });
        return;
      }
      
      const token = generateToken(user._id.toString(), user.email);
      
      res.json({
        success: true,
        message: 'Login successful',
        data: {
          user: {
            id: user._id,
            email: user.email,
            username: user.username,
            createdAt: user.createdAt
          },
          token
        }
      });
    } else {
      // Use in-memory storage
      console.log('Using in-memory storage for login');
      
      const emailLower = email.toLowerCase();
      let foundUser: InMemoryUser | undefined;
      
      for (const user of inMemoryUsers.values()) {
        if (user.email === emailLower) {
          foundUser = user;
          break;
        }
      }
      
      if (!foundUser) {
        res.status(401).json({
          success: false,
          message: 'Invalid credentials'
        });
        return;
      }
      
      const isMatch = await bcrypt.compare(password, foundUser.password);
      
      if (!isMatch) {
        res.status(401).json({
          success: false,
          message: 'Invalid credentials'
        });
        return;
      }
      
      const token = generateToken(foundUser._id, foundUser.email);
      
      res.json({
        success: true,
        message: 'Login successful (in-memory mode)',
        data: {
          user: {
            id: foundUser._id,
            email: foundUser.email,
            username: foundUser.username,
            createdAt: foundUser.createdAt
          },
          token
        }
      });
    }
  } catch (error) {
    console.error('Login error:', error);
    res.status(500).json({
      success: false,
      message: 'Server error during login'
    });
  }
});

// @route   GET /api/auth/profile
// @desc    Get current user profile
// @access  Private
router.get('/profile', authMiddleware, async (req: AuthRequest, res: Response): Promise<void> => {
  try {
    const isMongoConnected = await checkMongoConnection();
    
    if (isMongoConnected) {
      const user = await User.findById(req.userId).select('-password');
      
      if (!user) {
        res.status(404).json({
          success: false,
          message: 'User not found'
        });
        return;
      }
      
      res.json({
        success: true,
        data: {
          user: {
            id: user._id,
            email: user.email,
            username: user.username,
            createdAt: user.createdAt,
            updatedAt: user.updatedAt
          }
        }
      });
    } else {
      // Use in-memory storage
      const user = inMemoryUsers.get(req.userId!);
      
      if (!user) {
        res.status(404).json({
          success: false,
          message: 'User not found'
        });
        return;
      }
      
      res.json({
        success: true,
        data: {
          user: {
            id: user._id,
            email: user.email,
            username: user.username,
            createdAt: user.createdAt,
            updatedAt: user.updatedAt
          }
        }
      });
    }
  } catch (error) {
    console.error('Profile error:', error);
    res.status(500).json({
      success: false,
      message: 'Server error fetching profile'
    });
  }
});

// @route   PUT /api/auth/profile
// @desc    Update user profile
// @access  Private
router.put('/profile', authMiddleware, async (req: AuthRequest, res: Response): Promise<void> => {
  try {
    const { username } = req.body;
    const isMongoConnected = await checkMongoConnection();
    
    if (isMongoConnected) {
      const user = await User.findById(req.userId);
      
      if (!user) {
        res.status(404).json({
          success: false,
          message: 'User not found'
        });
        return;
      }
      
      if (username) {
        user.username = username;
      }
      
      await user.save();
      
      res.json({
        success: true,
        message: 'Profile updated successfully',
        data: {
          user: {
            id: user._id,
            email: user.email,
            username: user.username,
            updatedAt: user.updatedAt
          }
        }
      });
    } else {
      // Use in-memory storage
      const user = inMemoryUsers.get(req.userId!);
      
      if (!user) {
        res.status(404).json({
          success: false,
          message: 'User not found'
        });
        return;
      }
      
      if (username) {
        user.username = username;
        user.updatedAt = new Date();
      }
      
      res.json({
        success: true,
        message: 'Profile updated successfully',
        data: {
          user: {
            id: user._id,
            email: user.email,
            username: user.username,
            updatedAt: user.updatedAt
          }
        }
      });
    }
  } catch (error: any) {
    console.error('Update profile error:', error);
    
    if (error.name === 'ValidationError') {
      const messages = Object.values(error.errors).map((err: any) => err.message);
      res.status(400).json({
        success: false,
        message: messages.join(', ')
      });
      return;
    }
    
    res.status(500).json({
      success: false,
      message: 'Server error updating profile'
    });
  }
});

export default router;
